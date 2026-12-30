// SPDX-License-Identifier: GPL-2.0-or-later
// Boots the embedded kernel with no usable root filesystem and records its log.
// Success is a Linux boot log. A panic at "mount root" is the expected end.
#import <UIKit/UIKit.h>

#include <uml/emulator.h>

#include <fcntl.h>
#include <mach-o/getsect.h>
#include <mach-o/ldsyms.h>
#include <signal.h>
#include <stdio.h>
#include <unistd.h>

static NSString *LogPath() {
    NSString *documents = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    return [documents stringByAppendingPathComponent:@"boot.log"];
}

static void Boot() {
    const int log = open(LogPath().fileSystemRepresentation, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (log < 0) return;
    dup2(log, STDOUT_FILENO);
    dup2(log, STDERR_FILENO);
    const int null = open("/dev/null", O_RDONLY);
    if (null >= 0) dup2(null, STDIN_FILENO);

    // An empty disk: the engine requires a path, and this test never mounts it.
    NSString *disk = [NSTemporaryDirectory() stringByAppendingPathComponent:@"empty.img"];
    [[NSMutableData dataWithLength:1 << 20] writeToFile:disk atomically:YES];

    unsigned long size = 0;
    const uint8_t *kernel = getsectiondata(&_mh_execute_header, "__TEXT", "__uml_elf", &size);
    dprintf(STDERR_FILENO, "DroidShell: kernel section %lu bytes\n", size);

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
        "--guest-hibernation=off", "stderr=1", "con=null", "console=tty0",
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
