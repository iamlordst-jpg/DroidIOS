// SPDX-License-Identifier: GPL-2.0-or-later
// Boots the embedded kernel into a tiny generated initramfs and records its log.
// Success is the line "DroidIOS: hello from Linux userspace".
#import <UIKit/UIKit.h>

#include <uml/emulator.h>

#include "initrd.h"

#include <fcntl.h>
#include <mach-o/getsect.h>
#include <mach-o/ldsyms.h>
#include <signal.h>
#include <stdio.h>
#include <sys/socket.h>
#include <unistd.h>

static NSString *LogPath() {
    NSString *documents = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    return [documents stringByAppendingPathComponent:@"boot.log"];
}

static void Boot() {
    const int log = open(LogPath().fileSystemRepresentation, O_WRONLY | O_CREAT | O_TRUNC | O_APPEND, 0644);
    if (log < 0) return;
    // Host messages go straight to the file, so a panic cannot lose them.
    dup2(log, STDOUT_FILENO);
    dup2(log, STDERR_FILENO);
    const int null = open("/dev/null", O_RDONLY);
    if (null >= 0) dup2(null, STDIN_FILENO);

    // The guest serial port is one end of a socket. The other end is copied to the log.
    int console[2];
    if (socketpair(AF_UNIX, SOCK_STREAM, 0, console) != 0) return;
    const int host = console[0];
    [[[NSThread alloc] initWithBlock:^{
        char buffer[4096];
        ssize_t got;
        while ((got = read(host, buffer, sizeof(buffer))) > 0) (void)write(log, buffer, static_cast<size_t>(got));
    }] start];
    const std::string serial = "ssl0=fd:" + std::to_string(console[1]) + ",fd:" + std::to_string(console[1]);

    // Shows whether the app is still alive when the guest says nothing.
    [[[NSThread alloc] initWithBlock:^{
        for (int seconds = 10; seconds <= 120; seconds += 10) {
            sleep(10);
            dprintf(log, "DroidShell: alive after %d s\n", seconds);
        }
    }] start];

    // The engine requires a disk path. This test boots from the initramfs and never mounts it.
    NSString *disk = [NSTemporaryDirectory() stringByAppendingPathComponent:@"empty.img"];
    [[NSMutableData dataWithLength:1 << 20] writeToFile:disk atomically:YES];

    const std::vector<uint8_t> image = droid::initramfs();
    NSString *ramdisk = [NSTemporaryDirectory() stringByAppendingPathComponent:@"initrd.cpio"];
    [[NSData dataWithBytes:image.data() length:image.size()] writeToFile:ramdisk atomically:YES];
    const std::string initrd = std::string("initrd=") + ramdisk.fileSystemRepresentation;

    unsigned long size = 0;
    const uint8_t *kernel = getsectiondata(&_mh_execute_header, "__TEXT", "__uml_elf", &size);
    dprintf(STDERR_FILENO, "DroidShell 3: kernel section %lu bytes\n", size);

    uml_emulator_config config = {};
    config.abi_version = UML_EMULATOR_ABI_VERSION;
    config.struct_size = sizeof(config);
    config.rootfs_path = disk.fileSystemRepresentation;
    config.kernel_image = kernel;
    config.kernel_image_size = size;

    uml_emulator *emulator = nullptr;
    const int created = uml_emulator_create(&config, &emulator);
    dprintf(STDERR_FILENO, "DroidShell: create returned %d\n", created);
    if (created != 0) return;

    const char *const arguments[] = {
        "droidshell", "mem=256M", "ncpus=1", "--execution-engine=gadgets",
        "--guest-hibernation=off", "stderr=1", "con=null", serial.c_str(),
        "console=ttyS0", "ignore_loglevel", initrd.c_str(),
    };
    const int count = static_cast<int>(sizeof(arguments) / sizeof(arguments[0]));
    const int result = uml_emulator_run(emulator, count, arguments, nullptr);
    dprintf(STDERR_FILENO, "DroidShell: run returned %d\n", result);
}

@interface ShellViewController : UIViewController
@end

@implementation ShellViewController {
    UITextView *_text;
    UIButton *_boot;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    _text = [[UITextView alloc] init];
    _text.editable = NO;
    _text.font = [UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightRegular];

    _boot = [UIButton buttonWithType:UIButtonTypeSystem];
    [_boot setTitle:@"Boot kernel" forState:UIControlStateNormal];
    [_boot addTarget:self action:@selector(boot) forControlEvents:UIControlEventTouchUpInside];

    UIButton *copy = [UIButton buttonWithType:UIButtonTypeSystem];
    [copy setTitle:@"Copy log" forState:UIControlStateNormal];
    [copy addTarget:self action:@selector(copyLog) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[ _text, _boot, copy ]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:stack];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],
        [stack.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],
    ]];
    // Shows the log of the previous launch, which survives a kernel panic.
    [self reload];
    [NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(reload) userInfo:nil repeats:YES];
}

- (void)reload {
    NSData *data = [NSData dataWithContentsOfFile:LogPath()];
    if (data == nil) return;
    NSString *log = [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding];
    if (![log isEqualToString:_text.text]) _text.text = log;
}

- (void)boot {
    _boot.enabled = NO;
    NSThread *thread = [[NSThread alloc] initWithBlock:^{ Boot(); }];
    thread.stackSize = 8 << 20;
    [thread start];
}

- (void)copyLog {
    UIPasteboard.generalPasteboard.string = _text.text;
}
@end

@interface SceneDelegate : UIResponder <UIWindowSceneDelegate>
@property(nonatomic, strong) UIWindow *window;
@end

@implementation SceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    if (![scene isKindOfClass:UIWindowScene.class]) return;
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = [[ShellViewController alloc] init];
    [self.window makeKeyAndVisible];
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@end

@implementation AppDelegate
- (UISceneConfiguration *)application:(UIApplication *)application
    configurationForConnectingSceneSession:(UISceneSession *)session
                                   options:(UISceneConnectionOptions *)options {
    UISceneConfiguration *configuration = [[UISceneConfiguration alloc] initWithName:nil sessionRole:session.role];
    configuration.delegateClass = SceneDelegate.class;
    return configuration;
}
@end

int main(int argc, char *argv[]) {
    // The kernel's timer signal must stay blocked in every application thread.
    sigset_t blocked;
    (void)sigemptyset(&blocked);
    (void)sigaddset(&blocked, SIGALRM);
    pthread_sigmask(SIG_BLOCK, &blocked, nullptr);
    signal(SIGPIPE, SIG_IGN);
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass(AppDelegate.class));
    }
}
