#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static BOOL gGGUseFallbackAppGroup = NO;

@interface NSFileManager (GGSideloadSupport)
- (NSURL *)gg_sideload_containerURLForSecurityApplicationGroupIdentifier:(NSString *)groupIdentifier;
@end

@implementation NSFileManager (GGSideloadSupport)

- (NSURL *)gg_sideload_containerURLForSecurityApplicationGroupIdentifier:(NSString *)groupIdentifier {
    NSURL *realURL = [self gg_sideload_containerURLForSecurityApplicationGroupIdentifier:groupIdentifier];
    if (realURL != nil) {
        return realURL;
    }
    NSArray<NSURL *> *urls = [self URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask];
    NSURL *docsURL = [urls firstObject];
    if (docsURL == nil) {
        docsURL = [NSURL fileURLWithPath:[NSHomeDirectory() stringByAppendingPathComponent:@"Documents"] isDirectory:YES];
    }
    NSURL *fallbackURL = [docsURL URLByAppendingPathComponent:@"GGAppGroup" isDirectory:YES];
    [self createDirectoryAtURL:fallbackURL withIntermediateDirectories:YES attributes:nil error:nil];
    return fallbackURL;
}

@end

@interface NSUserDefaults (GGSideloadSupport)
- (instancetype)gg_sideload_initWithSuiteName:(NSString *)suitename;
@end

@implementation NSUserDefaults (GGSideloadSupport)

- (instancetype)gg_sideload_initWithSuiteName:(NSString *)suitename {
    if (gGGUseFallbackAppGroup && suitename != nil && [suitename hasPrefix:@"group."]) {
        suitename = [@"gg.sideload." stringByAppendingString:suitename];
    }
    return [self gg_sideload_initWithSuiteName:suitename];
}

@end

static void GGInstallSideloadSupport(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSString *bundleId = [[NSBundle mainBundle] bundleIdentifier];
        if (bundleId.length > 0) {
            NSString *groupName = [@"group." stringByAppendingString:bundleId];
            NSURL *probe = [[NSFileManager defaultManager] containerURLForSecurityApplicationGroupIdentifier:groupName];
            gGGUseFallbackAppGroup = (probe == nil);
        } else {
            gGGUseFallbackAppGroup = YES;
        }

        Method origFM = class_getInstanceMethod([NSFileManager class], @selector(containerURLForSecurityApplicationGroupIdentifier:));
        Method swizFM = class_getInstanceMethod([NSFileManager class], @selector(gg_sideload_containerURLForSecurityApplicationGroupIdentifier:));
        if (origFM != NULL && swizFM != NULL) {
            method_exchangeImplementations(origFM, swizFM);
        }

        if (gGGUseFallbackAppGroup) {
            Method origUD = class_getInstanceMethod([NSUserDefaults class], @selector(initWithSuiteName:));
            Method swizUD = class_getInstanceMethod([NSUserDefaults class], @selector(gg_sideload_initWithSuiteName:));
            if (origUD != NULL && swizUD != NULL) {
                method_exchangeImplementations(origUD, swizUD);
            }
        }
    });
}

int main(int argc, char *argv[]) {
    @autoreleasepool {
        GGInstallSideloadSupport();
        return UIApplicationMain(argc, argv, @"Application", @"AppDelegate");
    }
}
