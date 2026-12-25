#import <Cocoa/Cocoa.h>

static void showError(NSString *detail) {
    [NSApp activateIgnoringOtherApps:YES];
    NSAlert *alert = [NSAlert new];
    alert.messageText = @"无法打开《暮堡换岗》";
    alert.informativeText = detail;
    [alert addButtonWithTitle:@"知道了"];
    [alert runModal];
}

static NSString *previewFlag(void) {
    if ([NSBundle.mainBundle objectForInfoDictionaryKey:@"EmberSeed"]) return @"--ember-preview";
    if ([NSBundle.mainBundle objectForInfoDictionaryKey:@"CrimsonSeed"]) return @"--crimson-preview";
    if ([NSBundle.mainBundle objectForInfoDictionaryKey:@"AzureSeed"]) return @"--azure-preview";
    return nil;
}

// Only reuse a Godot instance launched for this project, never an editor.
static BOOL isThisGame(NSRunningApplication *app, NSString *project) {
    NSTask *ps = [NSTask new];
    ps.executableURL = [NSURL fileURLWithPath:@"/bin/ps"];
    ps.arguments = @[@"-ww", @"-p", @(app.processIdentifier).stringValue, @"-o", @"command="];
    NSPipe *output = [NSPipe pipe];
    ps.standardOutput = output;
    if (![ps launchAndReturnError:NULL]) return NO;
    NSString *cmd = [[NSString alloc] initWithData:output.fileHandleForReading.readDataToEndOfFile encoding:NSUTF8StringEncoding];
    if (!cmd || [cmd containsString:@" --editor"] || [cmd containsString:@" --headless"] ||
        [cmd containsString:@" --quit-after"]) return NO;
    if (previewFlag()) {
        return [cmd containsString:[NSString stringWithFormat:@" --path %@ -- %@ ", project, previewFlag()]];
    }
    if ([cmd containsString:@" --ember-preview"] || [cmd containsString:@" --azure-preview"] || [cmd containsString:@" --crimson-preview"]) return NO;
    NSRange flag = [cmd rangeOfString:@" --path "];
    if (flag.location == NSNotFound) return NO;
    NSString *args = [cmd substringFromIndex:NSMaxRange(flag)];
    NSRange end = [args rangeOfString:@" --resolution 1280x720"];
    if (end.location == NSNotFound) return NO;
    // A window opened before the move still reports the former project path.
    NSString *running = [args substringToIndex:end.location];
    return [running.stringByResolvingSymlinksInPath isEqualToString:project.stringByResolvingSymlinksInPath];
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSString *project = [NSBundle.mainBundle objectForInfoDictionaryKey:@"GameProject"];
        for (NSRunningApplication *app in [NSRunningApplication runningApplicationsWithBundleIdentifier:@"org.godotengine.godot"]) {
            if (isThisGame(app, project)) {
                [app unhide];
                [app activateWithOptions:NSApplicationActivateAllWindows | NSApplicationActivateIgnoringOtherApps];
                return 0;
            }
        }
        if (![NSFileManager.defaultManager isReadableFileAtPath:[project stringByAppendingPathComponent:@"project.godot"]]) {
            showError([@"请检查游戏工程是否仍在以下位置，以及启动器是否有权读取桌面文件夹。\n\n" stringByAppendingString:project]);
            return 1;
        }
        NSURL *engine = [NSURL fileURLWithPath:@"/Applications/Godot.app"];
        if (![NSFileManager.defaultManager fileExistsAtPath:engine.path]) {
            showError(@"请将 Godot 4.8 放入“应用程序”文件夹，再打开游戏。");
            return 1;
        }
        NSWorkspaceOpenConfiguration *options = [NSWorkspaceOpenConfiguration configuration];
        NSString *seed = [NSBundle.mainBundle objectForInfoDictionaryKey:@"EmberSeed"]
            ?: [NSBundle.mainBundle objectForInfoDictionaryKey:@"CrimsonSeed"]
            ?: [NSBundle.mainBundle objectForInfoDictionaryKey:@"AzureSeed"];
        // Keep the argument order distinct for the installed forest launcher.
        if (seed) {
            options.arguments = @[@"--resolution", @"1280x720", @"--path", project, @"--", previewFlag(), [@"--seed=" stringByAppendingString:seed]];
        } else {
            options.arguments = @[@"--path", project, @"--resolution", @"1280x720"];
        }
        options.createsNewApplicationInstance = YES;
        options.activates = YES;
        [NSWorkspace.sharedWorkspace openApplicationAtURL:engine configuration:options completionHandler:^(NSRunningApplication *app, NSError *error) {
            if (!app) showError(error.localizedDescription ?: @"请检查 Godot 是否能正常打开。");
            [NSApp terminate:nil];
        }];
        [NSApp run];
    }
    return 0;
}
