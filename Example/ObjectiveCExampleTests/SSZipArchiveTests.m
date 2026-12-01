//
//  SSZipArchiveTests.m
//  SSZipArchiveTests
//
//  Created by Sam Soffes on 10/3/11.
//  Copyright (c) 2011-2014 Sam Soffes. All rights reserved.
//


#if COCOAPODS
#import <SSZipArchive.h>
#else
#import <ZipArchive.h>
#endif

#import <XCTest/XCTest.h>
#import <CommonCrypto/CommonDigest.h>

#import "CollectingDelegate.h"
#import "CancelDelegate.h"
#import "ProgressDelegate.h"

@interface SSZipArchiveTests : XCTestCase
@end

@interface NSString (SSZipArchive)
- (NSString *)_sanitizedPath;
@end

#if TARGET_OS_TV
@interface SSZipArchive (HardLinksInsteadOfSymbolicLinks)
+ (void)_setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:(BOOL)always;
@end
#endif

@implementation SSZipArchiveTests

int twentyMB = 20 * 1024 * 1024;

- (void)setUp {
    [super setUp];
}

- (void)tearDown {
    [super tearDown];
    [[NSFileManager defaultManager] removeItemAtPath:[self _cachesPath:nil] error:nil];
}


- (void)testZipping {
    // use extracted files from [-testUnzipping]
    [self testUnzipping];
    
    NSString *inputPath = [self _cachesPath:@"Regular"];
    NSArray *inputPaths = @[[inputPath stringByAppendingPathComponent:@"Readme.markdown"],
                            [inputPath stringByAppendingPathComponent:@"LICENSE"]];

    NSString *outputPath = [self _cachesPath:@"Zipped"];

    NSString *archivePath = [outputPath stringByAppendingPathComponent:@"CreatedArchive.zip"];
    BOOL success = [SSZipArchive createZipFileAtPath:archivePath withFilesAtPaths:inputPaths];
    
    XCTAssertTrue(success, @"create zip failure");
    // TODO: Make sure the files are actually zipped. They are, but the test should be better.
    XCTAssertTrue([[NSFileManager defaultManager] fileExistsAtPath:archivePath], @"Archive created");
    
    BOOL protected = [SSZipArchive isFilePasswordProtectedAtPath:archivePath];
    XCTAssertFalse(protected, @"has no password");
}


- (void)testZippingWithPassword {
    // use extracted files from [-testUnzipping]
    [self testUnzipping];
    
    NSString *inputPath = [self _cachesPath:@"Regular"];
    NSArray *inputPaths = @[[inputPath stringByAppendingPathComponent:@"Readme.markdown"],
                            [inputPath stringByAppendingPathComponent:@"LICENSE"]];
    
    NSString *outputPath = [self _cachesPath:@"Zipped"];
    
    NSString *archivePath = [outputPath stringByAppendingPathComponent:@"CreatedArchive.zip"];
    BOOL success = [SSZipArchive createZipFileAtPath:archivePath withFilesAtPaths:inputPaths withPassword:@"dolphins🐋"];
    
    XCTAssertTrue(success, @"create zip failure");
    // TODO: Make sure the files are actually zipped. They are, but the test should be better.
    XCTAssertTrue([[NSFileManager defaultManager] fileExistsAtPath:archivePath], @"Archive created");
    
    BOOL protected = [SSZipArchive isFilePasswordProtectedAtPath:archivePath];
    XCTAssertTrue(protected, @"has password");
}


- (void)testZippingWithZeroLengthPassword {
    // use extracted files from [-testUnzipping]
    [self testUnzipping];
    
    NSString *inputPath = [self _cachesPath:@"Regular"];
    NSArray *inputPaths = @[[inputPath stringByAppendingPathComponent:@"Readme.markdown"],
                            [inputPath stringByAppendingPathComponent:@"LICENSE"]];
    
    NSString *outputPath = [self _cachesPath:@"Zipped"];
    
    NSString *archivePath = [outputPath stringByAppendingPathComponent:@"CreatedArchive.zip"];
    BOOL success = [SSZipArchive createZipFileAtPath:archivePath withFilesAtPaths:inputPaths withPassword:@""];
    
    XCTAssertTrue(success, @"create zip failure");
    // TODO: Make sure the files are actually zipped. They are, but the test should be better.
    XCTAssertTrue([[NSFileManager defaultManager] fileExistsAtPath:archivePath], @"Archive created");
    
    BOOL protected = [SSZipArchive isFilePasswordProtectedAtPath:archivePath];
    XCTAssertTrue(protected, @"has password");
}


- (void)testDirectoryZipping {
    // use Unicode as folder (has a file in root and a file in subfolder)
    [self testUnzippingWithUnicodeFilenameInside];
    NSString *inputPath = [self _cachesPath:@"Unicode"];

    NSString *outputPath = [self _cachesPath:@"FolderZipped"];
    NSString *archivePath = [outputPath stringByAppendingPathComponent:@"ArchiveWithFolders.zip"];

    BOOL success = [SSZipArchive createZipFileAtPath:archivePath withContentsOfDirectory:inputPath];
    XCTAssertTrue(success, @"create zip failure");
    XCTAssertTrue([[NSFileManager defaultManager] fileExistsAtPath:archivePath], @"Folder Archive created");
}

- (void)testMultipleZippping{
    NSArray *inputPaths = @[[[NSBundle bundleForClass: [self class]]pathForResource:@"0" ofType:@"m4a"],
                            [[NSBundle bundleForClass: [self class]]pathForResource:@"1" ofType:@"m4a"],
                            [[NSBundle bundleForClass: [self class]]pathForResource:@"2" ofType:@"m4a"],
                            [[NSBundle bundleForClass: [self class]]pathForResource:@"3" ofType:@"m4a"],
                            [[NSBundle bundleForClass: [self class]]pathForResource:@"4" ofType:@"m4a"],
                            [[NSBundle bundleForClass: [self class]]pathForResource:@"5" ofType:@"m4a"],
                            [[NSBundle bundleForClass: [self class]]pathForResource:@"6" ofType:@"m4a"],
                            [[NSBundle bundleForClass: [self class]]pathForResource:@"7" ofType:@"m4a"]
                            ];
    NSString *outputPath = [self _cachesPath:@"Zipped"];

    // this is a monster
    // if testing on iOS, within 30 loops it will fail; however, on OS X, it may take about 900 loops
    for (int test = 0; test < 20; test++)
    {
        // Zipping
        NSString *archivePath = [outputPath stringByAppendingPathComponent:[NSString stringWithFormat:@"queue_test_%d.zip", test]];

        BOOL success = [SSZipArchive createZipFileAtPath:archivePath withFilesAtPaths:inputPaths];
        XCTAssertTrue(success, @"create zip failure");
        
        long long threshold = 510000; // 510kB:size slightly smaller than a successful zip, but much larger than a failed one
        long long fileSize = [[[NSFileManager defaultManager] attributesOfItemAtPath:archivePath error:nil][NSFileSize] longLongValue];
        XCTAssertTrue(fileSize > threshold, @"zipping failed at %@!", archivePath);
    }
}

- (void)testUnzipping {
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"TestArchive" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"Regular"];

    id<SSZipArchiveDelegate> delegate = [ProgressDelegate new];
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath delegate:delegate];
    XCTAssertTrue(success, @"unzip failure");
    
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSString *testPath = [outputPath stringByAppendingPathComponent:@"Readme.markdown"];
    XCTAssertTrue([fileManager fileExistsAtPath:testPath], @"Readme unzipped");

    testPath = [outputPath stringByAppendingPathComponent:@"LICENSE"];
    XCTAssertTrue([fileManager fileExistsAtPath:testPath], @"LICENSE unzipped");
}

- (void)testSmallFileUnzipping {
    NSString *zipPath = [[NSBundle bundleForClass: [self class]] pathForResource:@"TestArchive" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"Regular"];

    id<SSZipArchiveDelegate> delegate = [ProgressDelegate new];
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath delegate:delegate];
    XCTAssertTrue(success, @"unzip failure");
    
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSString *testPath = [outputPath stringByAppendingPathComponent:@"Readme.markdown"];
    XCTAssertTrue([fileManager fileExistsAtPath:testPath], @"Readme unzipped");

    testPath = [outputPath stringByAppendingPathComponent:@"LICENSE"];
    XCTAssertTrue([fileManager fileExistsAtPath:testPath], @"LICENSE unzipped");
}

-(void)testAppendingToZip {
    // zip files and create "CreatedArchive.zip"
    [self testZipping];
    
    NSString *outputPath = [self _cachesPath:@"Zipped"];
    NSString *archivePath = [outputPath stringByAppendingPathComponent:@"CreatedArchive.zip"];
    long long initialFileSize = [[[NSFileManager defaultManager] attributesOfItemAtPath:archivePath error:NULL][NSFileSize] longLongValue];
    
    SSZipArchive* zip = [[SSZipArchive alloc] initWithPath:archivePath];
    
    BOOL didOpenForAppending = [zip openForAppending];
    XCTAssertTrue(didOpenForAppending, @"Opened for appending");
    
    NSData* testData = [@"test contents" dataUsingEncoding:NSUTF8StringEncoding];
    BOOL didAppendFile = [zip writeData:testData filename:@"testData.txt" withPassword:NULL];
    XCTAssertTrue(didAppendFile, @"Did add file");
    
    BOOL didClose = [zip close];
    XCTAssertTrue(didClose, @"Can close zip");
    
    // TODO: Make sure the files are actually zipped. They are, but the test should be better.
    XCTAssertTrue([[NSFileManager defaultManager] fileExistsAtPath:archivePath], @"Archive created");
    
    long long fileSizeAfterAppend = [[[NSFileManager defaultManager] attributesOfItemAtPath:archivePath error:NULL][NSFileSize] longLongValue];
    XCTAssertGreaterThan(fileSizeAfterAppend, initialFileSize);    
}

- (void)testUnzippingProgress {
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"TestArchive" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"Progress"];

    ProgressDelegate *delegate = [ProgressDelegate new];
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath delegate:delegate];
    XCTAssertTrue(success, @"unzip failure");
    
    // 4 events: the first, then for each of the two files one, then the final event
    XCTAssertTrue(4 == [delegate->progressEvents count], @"Expected 4 progress events");
    XCTAssertTrue(0 == [delegate->progressEvents[0] intValue]);
    XCTAssertTrue(619 == [delegate->progressEvents[1] intValue]);
    XCTAssertTrue(1114 == [delegate->progressEvents[2] intValue]);
    XCTAssertTrue(1436 == [delegate->progressEvents[3] intValue]);
}


- (void)testUnzippingWithPassword {
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"TestPasswordArchive" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"Password"];

    NSError *error = nil;
    id<SSZipArchiveDelegate> delegate = [ProgressDelegate new];
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath overwrite:YES password:@"passw0rd" error:&error delegate:delegate];
    XCTAssertTrue(success, @"unzip failure");
    
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSString *testPath = [outputPath stringByAppendingPathComponent:@"Readme.markdown"];
    XCTAssertTrue([fileManager fileExistsAtPath:testPath], @"Readme unzipped");

    testPath = [outputPath stringByAppendingPathComponent:@"LICENSE"];
    XCTAssertTrue([fileManager fileExistsAtPath:testPath], @"LICENSE unzipped");
}

- (void)testUnzippingWithAESPassword {
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"TestAESPasswordArchive" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"Password"];
    
    NSError *error = nil;
    id<SSZipArchiveDelegate> delegate = [ProgressDelegate new];
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath overwrite:YES password:@"passw0rd" error:&error delegate:delegate];
    XCTAssertTrue(success, @"unzip failure");
    
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSString *testPath = [outputPath stringByAppendingPathComponent:@"README.md"];
    XCTAssertTrue([fileManager fileExistsAtPath:testPath], @"Readme unzipped");
    
    testPath = [outputPath stringByAppendingPathComponent:@"LICENSE.txt"];
    XCTAssertTrue([fileManager fileExistsAtPath:testPath], @"LICENSE unzipped");
}

- (void)testUnzippingWithInvalidPassword {
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"TestPasswordArchive" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"Password"];
    
    NSError *error = nil;
    id<SSZipArchiveDelegate> delegate = [ProgressDelegate new];
    // correct password is "passw0rd", so "passw0rd123" should be incorrect
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath overwrite:YES password:@"passw0rd123" error:&error delegate:delegate];
    XCTAssertFalse(success, @"unzip failure");
    
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSString *testPath = [outputPath stringByAppendingPathComponent:@"Readme.markdown"];
    XCTAssertFalse([fileManager fileExistsAtPath:testPath], @"Readme not unzipped");
    
    testPath = [outputPath stringByAppendingPathComponent:@"LICENSE"];
    XCTAssertFalse([fileManager fileExistsAtPath:testPath], @"LICENSE not unzipped");
}

- (void)testUnzippingWithInvalidPassword2 {
    XCTSkip("https://github.com/ZipArchive/ZipArchive/issues/633");
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"TestPasswordArchive2" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"Password"];
    
    NSError *error = nil;
    id<SSZipArchiveDelegate> delegate = [ProgressDelegate new];
    // correct password is "aaabbb", so "1989" should be incorrect
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath overwrite:YES password:@"1989" error:&error delegate:delegate];
    XCTAssertFalse(success, @"unzip failure");
    
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSString *testPath = [outputPath stringByAppendingPathComponent:@"test.txt"];
    XCTAssertFalse([fileManager fileExistsAtPath:testPath], @"test.txt not unzipped");
}

- (void)testIsPasswordInvalidForArchiveAtPath {
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"TestPasswordArchive" ofType:@"zip"];
    
    NSError *error = nil;
    
    BOOL fileHasValidPassword = [SSZipArchive isPasswordValidForArchiveAtPath:zipPath password:@"passw0rd" error:&error];
    
    XCTAssertTrue(fileHasValidPassword, @"Valid password reports false.");
    
    BOOL fileHasInvalidValidPassword = [SSZipArchive isPasswordValidForArchiveAtPath:zipPath password:@"passw0rd123" error:&error];
    
    XCTAssertFalse(fileHasInvalidValidPassword, @"Invalid password reports true.");
}

- (void)testIsPasswordInvalidForArchiveAtPath2 {
    XCTSkip("https://github.com/ZipArchive/ZipArchive/issues/633");
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"TestPasswordArchive2" ofType:@"zip"];

    NSError *error = nil;

    BOOL fileHasValidPassword = [SSZipArchive isPasswordValidForArchiveAtPath:zipPath password:@"aaabbb" error:&error];

    XCTAssertTrue(fileHasValidPassword, @"Valid password reports false.");

    BOOL fileHasInvalidValidPassword = [SSZipArchive isPasswordValidForArchiveAtPath:zipPath password:@"1989" error:&error];

    XCTAssertFalse(fileHasInvalidValidPassword, @"Invalid password reports true.");
}

- (void)testIsPasswordValidForDirectory {
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"PasswordArchiveWithFolder" ofType:@"zip"];

    BOOL fileHasValidPassword = [SSZipArchive isPasswordValidForArchiveAtPath:zipPath password:@"passw0rd" error:nil];
    XCTAssertTrue(fileHasValidPassword, @"is Password Valid");
}

- (void)testIsFilePasswordProtectedAtPath {
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"TestArchive" ofType:@"zip"];
    
    BOOL protected = [SSZipArchive isFilePasswordProtectedAtPath:zipPath];
    XCTAssertFalse(protected, @"has no password");
    
    
    NSString *zipWithPasswordPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"TestPasswordArchive" ofType:@"zip"];
    
    protected = [SSZipArchive isFilePasswordProtectedAtPath:zipWithPasswordPath];
    XCTAssertTrue(protected, @"has password");
}

- (void)testZippingAndUnzippingWithUnicodePassword {
    
    /********** Zipping ********/
    
    // use extracted files from [-testUnzipping]
    [self testUnzipping];
    NSString *inputPath = [self _cachesPath:@"Regular"];
    NSArray *inputPaths = @[[inputPath stringByAppendingPathComponent:@"Readme.markdown"],
                            [inputPath stringByAppendingPathComponent:@"LICENSE"]];
    
    NSString *outputPath = [self _cachesPath:@"Zipped"];
    
    NSString *archivePath = [outputPath stringByAppendingPathComponent:@"CreatedUnicodePasswordArchive.zip"];
    BOOL success = [SSZipArchive createZipFileAtPath:archivePath withFilesAtPaths:inputPaths withPassword:@"ꊐ⌒Ⅳ🤐"];
    
    XCTAssertTrue(success, @"create zip failure");
    XCTAssertTrue([[NSFileManager defaultManager] fileExistsAtPath:archivePath], @"Archive created");
    
    /********** Unzipping ********/
    
    outputPath = [self _cachesPath:@"UnicodePassword"];
    
    NSError *error = nil;
    id<SSZipArchiveDelegate> delegate = [ProgressDelegate new];
    success = [SSZipArchive unzipFileAtPath:archivePath toDestination:outputPath overwrite:YES password:@"ꊐ⌒Ⅳ🤐" error:&error delegate:delegate];
    XCTAssertTrue(success, @"unzip failure");
    
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSString *testPath = [outputPath stringByAppendingPathComponent:@"Readme.markdown"];
    XCTAssertTrue([fileManager fileExistsAtPath:testPath], @"Readme unzipped");
    
    testPath = [outputPath stringByAppendingPathComponent:@"LICENSE"];
    XCTAssertTrue([fileManager fileExistsAtPath:testPath], @"LICENSE unzipped");
}


- (void)testUnzippingTruncatedFileFix {
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"IncorrectHeaders" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"IncorrectHeaders"];

    id<SSZipArchiveDelegate> delegate = [ProgressDelegate new];
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath delegate:delegate];
    XCTAssertTrue(success, @"unzip failure");

    NSString *intendedReadmeTxtSHA256 = @"b389c1b182306c9fa68a38f667a6ac35863b6d670ae98954403c265ffe67e9bc";

    NSString *filePath = [outputPath stringByAppendingPathComponent:@"IncorrectHeaders/Readme.txt"];
    NSData *data = [NSData dataWithContentsOfFile:filePath];

    NSString *actualReadmeTxtSHA256 = [self _calculateSHA256Hash:data];
    XCTAssertTrue([actualReadmeTxtSHA256 isEqualToString:intendedReadmeTxtSHA256], @"Readme.txt SHA256 digest should match original.");
}


- (void)testUnzippingWithSymlinkedFileInside {

    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"SymbolicLink" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"SymbolicLink"];

    id<SSZipArchiveDelegate> delegate = [ProgressDelegate new];
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath preserveAttributes:YES overwrite:YES symlinksValidWithin:nil nestedZipLevel:0 password:nil error:nil delegate:delegate progressHandler:nil completionHandler:nil];
    XCTAssertTrue(success, @"unzip failure");
    
    NSString *testSymlink = [outputPath stringByAppendingPathComponent:@"SymbolicLink/Xcode.app"];

    NSError *error = nil;
    NSDictionary *info = [[NSFileManager defaultManager] attributesOfItemAtPath: testSymlink error: &error];
    BOOL fileIsSymbolicLink = info[NSFileType] == NSFileTypeSymbolicLink;
    XCTAssertTrue(fileIsSymbolicLink, @"Symbolic links should persist from the original archive to the outputted files.");
}

- (void)testUnzippingWithSymlinkedFileEscapingOutputDirectory {

    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"SymbolicLink" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"SymbolicLink"];

    id<SSZipArchiveDelegate> delegate = [ProgressDelegate new];
    NSError *error = nil;
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath overwrite:YES password:nil error:&error delegate:delegate];
    
    XCTAssertFalse(success, @"Escaping symlink unpacked");
    XCTAssertNotNil(error, @"Error not reported");
    XCTAssertEqualObjects(error.domain, SSZipArchiveErrorDomain, @"Invalid error domain");
    XCTAssertEqual(error.code, SSZipArchiveErrorCodeSymlinkEscapesTargetDirectory, @"Invalid error code");
}

- (void)testUnzippingWithRelativeSymlink {

    NSString *resourceName = @"RelativeSymbolicLink";
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:resourceName ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:resourceName];

    id<SSZipArchiveDelegate> delegate = [ProgressDelegate new];
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath delegate:delegate];
    XCTAssertTrue(success, @"unzip failure");
    
    // Determine where the symlinks are
    NSString *subfolderName = @"symlinks";
    NSString *testBasePath = [NSString pathWithComponents:@[outputPath]];
    NSString *testSymlinkFolder = [NSString pathWithComponents:@[testBasePath, subfolderName, @"folderSymlink"]];
    NSString *testSymlinkFile = [NSString pathWithComponents:@[testBasePath, subfolderName, @"fileSymlink"]];

    NSDictionary *fileAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:testSymlinkFile error: nil];
    BOOL fileIsSymbolicLink = fileAttributes[NSFileType] == NSFileTypeSymbolicLink;
    XCTAssertTrue(fileIsSymbolicLink, @"Relative symbolic links should persist from the original archive to the outputted files.");

    NSDictionary *folderAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:testSymlinkFolder error: nil];
    BOOL folderIsSymbolicLink = folderAttributes[NSFileType] == NSFileTypeSymbolicLink;
    XCTAssertTrue(folderIsSymbolicLink, @"Relative symbolic links should persist from the original archive to the outputted files.");
}

#if TARGET_OS_TV

// tvOS devices do not allow apps to create symbolic links. The Simulator does,
// so these tests switch the hard link behavior on explicitly.

- (void)testUnzippingRelativeSymlinksAsHardLinks {

    NSString *resourceName = @"RelativeSymbolicLink";
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:resourceName ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"RelativeSymbolicLinkAsHardLinks"];

    [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:YES];
    NSError *error = nil;
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath overwrite:YES password:nil error:&error];
    [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:NO];
    XCTAssertTrue(success, @"unzip failure");
    XCTAssertNil(error);

    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSString *realFile = [outputPath stringByAppendingPathComponent:@"symlinkedFile"];
    NSString *linkedFile = [NSString pathWithComponents:@[outputPath, @"symlinks", @"fileSymlink"]];
    NSString *linkedFolder = [NSString pathWithComponents:@[outputPath, @"symlinks", @"folderSymlink"]];

    NSDictionary *realFileAttributes = [fileManager attributesOfItemAtPath:realFile error:nil];
    NSDictionary *linkedFileAttributes = [fileManager attributesOfItemAtPath:linkedFile error:nil];
    XCTAssertEqualObjects(linkedFileAttributes[NSFileType], NSFileTypeRegular, @"The file link should be a regular file.");
    XCTAssertEqualObjects(linkedFileAttributes[NSFileSystemFileNumber], realFileAttributes[NSFileSystemFileNumber], @"The file link should be a hard link to its target.");
    XCTAssertEqualObjects([fileManager contentsAtPath:linkedFile], [fileManager contentsAtPath:realFile]);
    XCTAssertEqual([[fileManager contentsAtPath:linkedFile] length], (NSUInteger)32);

    NSDictionary *linkedFolderAttributes = [fileManager attributesOfItemAtPath:linkedFolder error:nil];
    XCTAssertEqualObjects(linkedFolderAttributes[NSFileType], NSFileTypeDirectory, @"The folder link should be a directory.");

    // unzipping into the same directory again replaces the hard links
    [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:YES];
    success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath overwrite:YES password:nil error:&error];
    [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:NO];
    XCTAssertTrue(success, @"second unzip failure");
    XCTAssertEqualObjects([fileManager attributesOfItemAtPath:linkedFile error:nil][NSFileType], NSFileTypeRegular);
}

- (void)testUnzippingLinkChainsAndFolderLinksAsHardLinks {

    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSString *inputPath = [self _cachesPath:@"HardLinksInput"];
    NSString *content = @"content of the real file";
    NSString *realFile = [inputPath stringByAppendingPathComponent:@"real.txt"];
    XCTAssertTrue([content writeToFile:realFile atomically:YES encoding:NSUTF8StringEncoding error:nil]);
    NSString *folder = [inputPath stringByAppendingPathComponent:@"folder"];
    NSString *links = [inputPath stringByAppendingPathComponent:@"links"];
    XCTAssertTrue([fileManager createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:nil]);
    XCTAssertTrue([fileManager createDirectoryAtPath:links withIntermediateDirectories:YES attributes:nil error:nil]);
    XCTAssertTrue([@"inside" writeToFile:[folder stringByAppendingPathComponent:@"inside.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil]);
    // a link inside a folder that another link points to
    XCTAssertTrue([fileManager createSymbolicLinkAtPath:[folder stringByAppendingPathComponent:@"toReal"] withDestinationPath:@"../real.txt" error:nil]);
    // a link, a link to that link, a link to a folder, a link through a folder link, a dangling link and two links to each other
    XCTAssertTrue([fileManager createSymbolicLinkAtPath:[links stringByAppendingPathComponent:@"first"] withDestinationPath:@"../real.txt" error:nil]);
    XCTAssertTrue([fileManager createSymbolicLinkAtPath:[links stringByAppendingPathComponent:@"second"] withDestinationPath:@"first" error:nil]);
    XCTAssertTrue([fileManager createSymbolicLinkAtPath:[links stringByAppendingPathComponent:@"folderLink"] withDestinationPath:@"../folder" error:nil]);
    XCTAssertTrue([fileManager createSymbolicLinkAtPath:[links stringByAppendingPathComponent:@"throughFolderLink"] withDestinationPath:@"folderLink/inside.txt" error:nil]);
    XCTAssertTrue([fileManager createSymbolicLinkAtPath:[links stringByAppendingPathComponent:@"dangling"] withDestinationPath:@"../missing.txt" error:nil]);
    XCTAssertTrue([fileManager createSymbolicLinkAtPath:[links stringByAppendingPathComponent:@"loopA"] withDestinationPath:@"loopB" error:nil]);
    XCTAssertTrue([fileManager createSymbolicLinkAtPath:[links stringByAppendingPathComponent:@"loopB"] withDestinationPath:@"loopA" error:nil]);

    NSString *archivePath = [[self _cachesPath:@"HardLinksArchive"] stringByAppendingPathComponent:@"links.zip"];
    BOOL success = [SSZipArchive createZipFileAtPath:archivePath withContentsOfDirectory:inputPath keepParentDirectory:NO compressionLevel:-1 password:nil AES:NO progressHandler:nil keepSymlinks:YES];
    XCTAssertTrue(success, @"create zip failure");

    NSString *outputPath = [self _cachesPath:@"HardLinksOutput"];
    [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:YES];
    NSError *error = nil;
    success = [SSZipArchive unzipFileAtPath:archivePath toDestination:outputPath overwrite:YES password:nil error:&error];
    [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:NO];
    XCTAssertTrue(success, @"unzip failure");
    XCTAssertNil(error);

    NSString *outputLinks = [outputPath stringByAppendingPathComponent:@"links"];
    NSData *expected = [content dataUsingEncoding:NSUTF8StringEncoding];
    for (NSString *name in @[@"first", @"second"]) {
        NSString *path = [outputLinks stringByAppendingPathComponent:name];
        XCTAssertEqualObjects([fileManager attributesOfItemAtPath:path error:nil][NSFileType], NSFileTypeRegular, @"%@ should be a regular file", name);
        XCTAssertEqualObjects([fileManager contentsAtPath:path], expected, @"%@ should have the content of the real file", name);
    }
    NSString *folderLink = [outputLinks stringByAppendingPathComponent:@"folderLink"];
    XCTAssertEqualObjects([fileManager attributesOfItemAtPath:folderLink error:nil][NSFileType], NSFileTypeDirectory);
    XCTAssertEqualObjects([fileManager contentsAtPath:[folderLink stringByAppendingPathComponent:@"inside.txt"]], [@"inside" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects([fileManager contentsAtPath:[folderLink stringByAppendingPathComponent:@"toReal"]], expected, @"a link inside a linked folder should be there");
    XCTAssertEqualObjects([fileManager contentsAtPath:[outputLinks stringByAppendingPathComponent:@"throughFolderLink"]], [@"inside" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects([fileManager contentsAtPath:[[outputPath stringByAppendingPathComponent:@"folder"] stringByAppendingPathComponent:@"toReal"]], expected);
    for (NSString *name in @[@"dangling", @"loopA", @"loopB"]) {
        XCTAssertNil([fileManager attributesOfItemAtPath:[outputLinks stringByAppendingPathComponent:name] error:nil], @"%@ should be left out", name);
    }
}

- (void)testUnzippingSymlinkToOutsideOfDestinationAsHardLinkLeavesItOut {

    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"SymbolicLink" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"SymbolicLinkAsHardLink"];

    [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:YES];
    NSError *error = nil;
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath preserveAttributes:YES overwrite:YES symlinksValidWithin:nil nestedZipLevel:0 password:nil error:&error delegate:nil progressHandler:nil completionHandler:nil];
    [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:NO];
    XCTAssertTrue(success, @"unzip failure");
    XCTAssertNil(error);

    NSString *link = [outputPath stringByAppendingPathComponent:@"SymbolicLink/Xcode.app"];
    XCTAssertNil([[NSFileManager defaultManager] attributesOfItemAtPath:link error:nil], @"A link to a target outside of the destination should be left out.");
}

- (void)testHardLinksResolveParentDirectoryOfFolderLinkLikeSymbolicLinks {

    // "alias/.." is the folder above the target of alias, not the folder above alias
    NSString *archivePath = [self _archiveNamed:@"HardLinksParentOfFolderLink" withEntries:@[
        @[@"real/nested/inner.txt", @"inner"],
        @[@"real/file.txt", @"right"],
        @[@"file.txt", @"wrong"],
        @[@"alias", @"->", @"real/nested"],
        @[@"second", @"->", @"alias/../file.txt"],
        @[@"third", @"->", @"alias/inner.txt"],
    ]];
    NSDictionary<NSString *, id> *files = [self _filesOfArchiveUnzippedWithHardLinks:archivePath named:@"HardLinksParentOfFolderLink"];

    XCTAssertEqualObjects(files[@"second"], [@"right" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects(files[@"third"], [@"inner" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects(files[@"alias/inner.txt"], [@"inner" dataUsingEncoding:NSUTF8StringEncoding]);
}

- (void)testHardLinksKeepEntriesBelowFolderLink {

    // entries below a link to a folder are written into that folder
    NSString *archivePath = [self _archiveNamed:@"HardLinksEntriesBelowFolderLink" withEntries:@[
        @[@"real/seed.txt", @"seed"],
        @[@"alias", @"->", @"real"],
        @[@"alias/new.txt", @"new"],
        @[@"alias/sub/deep.txt", @"deep"],
        @[@"alias/sub/link", @"->", @"../seed.txt"],
    ]];
    NSDictionary<NSString *, id> *files = [self _filesOfArchiveUnzippedWithHardLinks:archivePath named:@"HardLinksEntriesBelowFolderLink"];

    for (NSString *folder in @[@"real", @"alias"]) {
        XCTAssertEqualObjects(files[[folder stringByAppendingPathComponent:@"seed.txt"]], [@"seed" dataUsingEncoding:NSUTF8StringEncoding], @"%@", folder);
        XCTAssertEqualObjects(files[[folder stringByAppendingPathComponent:@"new.txt"]], [@"new" dataUsingEncoding:NSUTF8StringEncoding], @"%@", folder);
        XCTAssertEqualObjects(files[[folder stringByAppendingPathComponent:@"sub/deep.txt"]], [@"deep" dataUsingEncoding:NSUTF8StringEncoding], @"%@", folder);
        XCTAssertEqualObjects(files[[folder stringByAppendingPathComponent:@"sub/link"]], [@"seed" dataUsingEncoding:NSUTF8StringEncoding], @"%@", folder);
    }
}

- (void)testHardLinksKeepFolderLinkToFolderWithLinkLoop {

    // a loop of links inside a folder does not keep a link to that folder from being created
    NSString *archivePath = [self _archiveNamed:@"HardLinksFolderWithLinkLoop" withEntries:@[
        @[@"folder/file.txt", @"file"],
        @[@"folder/a", @"->", @"b"],
        @[@"folder/b", @"->", @"a"],
        @[@"folder/dangling", @"->", @"missing.txt"],
        @[@"alias", @"->", @"folder"],
        @[@"aliasOfAlias", @"->", @"alias"],
    ]];
    NSDictionary<NSString *, id> *files = [self _filesOfArchiveUnzippedWithHardLinks:archivePath named:@"HardLinksFolderWithLinkLoop"];

    XCTAssertEqualObjects(files[@"alias/file.txt"], [@"file" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects(files[@"aliasOfAlias/file.txt"], [@"file" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertNil(files[@"alias/a"]);
    XCTAssertNil(files[@"folder/a"]);
}

- (void)testHardLinksGiveTheSameFilesAsSymbolicLinks {

    NSString *archivePath = [self _archiveNamed:@"HardLinksMixed" withEntries:@[
        @[@"a/1.txt", @"1"],
        @[@"a/b/2.txt", @"2"],
        @[@"toFile", @"->", @"a/1.txt"],
        @[@"toFolder", @"->", @"a/b"],
        @[@"toFolder/3.txt", @"3"],
        @[@"toToFolder", @"->", @"toFolder"],
        @[@"toToFolder/4.txt", @"4"],
        @[@"deep/aboveFolderLink", @"->", @"../toFolder/../1.txt"],
        @[@"a/b/back", @"->", @"../../toFile"],
        @[@"early", @"->", @"late/5.txt"],
        @[@"late/5.txt", @"5"],
        @[@"c", @"->", @"a"],
        @[@"c/b/6.txt", @"6"],
        @[@"c/b/inner", @"->", @"2.txt"],
        @[@"toFile", @"->", @"a/b/2.txt"],
    ]];
    NSDictionary<NSString *, id> *files = [self _filesOfArchiveUnzippedWithHardLinks:archivePath named:@"HardLinksMixed"];

    NSDictionary<NSString *, NSString *> *expectedFiles = @{
        @"toFile": @"2", @"a/b/3.txt": @"3", @"toFolder/4.txt": @"4", @"toToFolder/2.txt": @"2",
        @"deep/aboveFolderLink": @"1", @"toFolder/back": @"2", @"early": @"5",
        @"a/b/6.txt": @"6", @"c/b/back": @"2", @"toToFolder/inner": @"2", @"c/1.txt": @"1",
    };
    for (NSString *name in expectedFiles) {
        XCTAssertEqualObjects(files[name], [expectedFiles[name] dataUsingEncoding:NSUTF8StringEncoding], @"%@", name);
    }

    // unzipping into the same folder again gives the same files
    NSString *outputPath = [self _cachesPath:@"HardLinksMixedHardLinks"];
    [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:YES];
    NSError *error = nil;
    BOOL success = [SSZipArchive unzipFileAtPath:archivePath toDestination:outputPath overwrite:YES password:nil error:&error];
    [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:NO];
    XCTAssertTrue(success, @"second unzip failure");
    XCTAssertNil(error);
    NSMutableDictionary<NSString *, id> *filesOfSecondUnzip = [NSMutableDictionary dictionary];
    [self _addFilesOfFolder:outputPath relativePath:@"" depth:0 toFiles:filesOfSecondUnzip];
    XCTAssertEqualObjects(filesOfSecondUnzip, files);
}

- (void)testHardLinksLeaveOutFolderLinksThatWouldContainThemselves {

    // as symbolic links these folders have no end: "dir/up/dir/up/...", "d/x/y/x/y/..."
    NSString *archivePath = [self _archiveNamed:@"HardLinksEndlessFolders" withEntries:@[
        @[@"dir/file.txt", @"file"],
        @[@"dir/up", @"->", @".."],
        @[@"dir/same", @"->", @"."],
        @[@"d/x", @"->", @"../e"],
        @[@"e/y", @"->", @"../d"],
        @[@"e/f.txt", @"f"],
        @[@"d/g.txt", @"g"],
        @[@"plain", @"->", @"dir/file.txt"],
        @[@"toDir", @"->", @"dir"],
        @[@"toE", @"->", @"e"],
        @[@"toToE", @"->", @"toE"],
    ]];
    NSString *outputPath = [self _unzipArchive:archivePath named:@"HardLinksEndlessFolders" withHardLinks:YES];
    NSFileManager *fileManager = [NSFileManager defaultManager];

    for (NSString *name in @[@"dir/up", @"dir/same", @"d/x", @"e/y", @"toDir/up", @"toDir/same", @"toE/y", @"toToE/y"]) {
        XCTAssertNil([fileManager attributesOfItemAtPath:[outputPath stringByAppendingPathComponent:name] error:nil], @"%@ should be left out", name);
    }
    // the links to these folders are there, without the links that were left out
    NSDictionary<NSString *, NSString *> *expectedFiles = @{
        @"plain": @"file", @"dir/file.txt": @"file", @"toDir/file.txt": @"file",
        @"e/f.txt": @"f", @"toE/f.txt": @"f", @"toToE/f.txt": @"f", @"d/g.txt": @"g",
    };
    for (NSString *name in expectedFiles) {
        XCTAssertEqualObjects([fileManager contentsAtPath:[outputPath stringByAppendingPathComponent:name]], [expectedFiles[name] dataUsingEncoding:NSUTF8StringEncoding], @"%@", name);
    }
    XCTAssertEqualObjects([fileManager attributesOfItemAtPath:[outputPath stringByAppendingPathComponent:@"toE"] error:nil][NSFileType], NSFileTypeDirectory);
}

- (void)testHardLinksStayInsideTheDestination {

    // "bridge/.." is the folder above the destination, so "escape" points next to the destination
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSString *outsidePath = [self _cachesPath:@"HardLinksEscapeOutside"];
    NSString *fileOutside = [outsidePath stringByAppendingPathComponent:@"existing.txt"];
    XCTAssertTrue([@"outside" writeToFile:fileOutside atomically:YES encoding:NSUTF8StringEncoding error:nil]);
    [fileManager removeItemAtPath:[outsidePath stringByAppendingPathComponent:@"new.txt"] error:nil];
    NSString *archivePath = [self _archiveNamed:@"HardLinksEscape" withEntries:@[
        @[@"target.txt", @"target"],
        @[@"bridge", @"->", @"."],
        @[@"escape", @"->", @"bridge/../HardLinksEscapeOutside"],
        @[@"escape/existing.txt", @"->", @"../HardLinksEscapeDestination/target.txt"],
        @[@"escape/new.txt", @"new"],
        @[@"after.txt", @"after"],
    ]];
    NSString *outputPath = [self _cachesPath:@"HardLinksEscapeDestination"];

    // an entry that leads outside of the destination fails the unzip, as a link to outside does
    [fileManager removeItemAtPath:outputPath error:nil];
    [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:YES];
    NSError *error = nil;
    BOOL success = [SSZipArchive unzipFileAtPath:archivePath toDestination:outputPath overwrite:YES password:nil error:&error];
    [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:NO];
    XCTAssertFalse(success);
    XCTAssertEqual(error.code, SSZipArchiveErrorCodeSymlinkEscapesTargetDirectory);
    XCTAssertEqualObjects([fileManager contentsAtPath:fileOutside], [@"outside" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertNil([fileManager attributesOfItemAtPath:[outsidePath stringByAppendingPathComponent:@"new.txt"] error:nil]);

    // with links to outside permitted, such entries are left out
    [fileManager removeItemAtPath:outputPath error:nil];
    [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:YES];
    error = nil;
    success = [SSZipArchive unzipFileAtPath:archivePath toDestination:outputPath preserveAttributes:YES overwrite:YES symlinksValidWithin:nil nestedZipLevel:0 password:nil error:&error delegate:nil progressHandler:nil completionHandler:nil];
    [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:NO];
    XCTAssertTrue(success);
    XCTAssertNil(error);
    XCTAssertEqualObjects([fileManager contentsAtPath:fileOutside], [@"outside" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertNil([fileManager attributesOfItemAtPath:[outsidePath stringByAppendingPathComponent:@"new.txt"] error:nil]);
    XCTAssertNil([fileManager attributesOfItemAtPath:[outputPath stringByAppendingPathComponent:@"escape"] error:nil]);
    XCTAssertEqualObjects([fileManager contentsAtPath:[outputPath stringByAppendingPathComponent:@"after.txt"]], [@"after" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects([fileManager contentsAtPath:[outputPath stringByAppendingPathComponent:@"bridge"]], nil, @"a link to the destination itself is left out");
}

- (void)testHardLinksLeaveOutEntriesBelowALoopOfLinks {

    NSString *archivePath = [self _archiveNamed:@"HardLinksEntryBelowLoop" withEntries:@[
        @[@"file.txt", @"file"],
        @[@"a", @"->", @"b"],
        @[@"b", @"->", @"a"],
        @[@"a/lost.txt", @"lost"],
        @[@"after.txt", @"after"],
    ]];
    NSDictionary<NSString *, id> *files = [self _filesOfArchiveUnzippedWithHardLinks:archivePath named:@"HardLinksEntryBelowLoop"];

    XCTAssertEqualObjects(files.allKeys.count == 2 ? @"two files" : [files.allKeys componentsJoinedByString:@", "], @"two files");
    XCTAssertEqualObjects(files[@"after.txt"], [@"after" dataUsingEncoding:NSUTF8StringEncoding]);
}

- (void)testHardLinksLeaveOutEntriesBelowALinkWithoutFolder {

    // an entry is only written through a link that leads to a folder
    NSString *archivePath = [self _archiveNamed:@"HardLinksEntryBelowNoFolder" withEntries:@[
        @[@"file.txt", @"file"],
        @[@"toFile", @"->", @"file.txt"],
        @[@"toFile/x.txt", @"x"],
        @[@"dangling", @"->", @"missing"],
        @[@"dangling/y.txt", @"y"],
        @[@"toLater", @"->", @"later"],
        @[@"toLater/z.txt", @"z"],
        @[@"later/file.txt", @"later"],
        @[@"after.txt", @"after"],
    ]];
    NSDictionary<NSString *, id> *files = [self _filesOfArchiveUnzippedWithHardLinks:archivePath named:@"HardLinksEntryBelowNoFolder"];

    XCTAssertNil(files[@"missing"]);
    XCTAssertNil(files[@"later/z.txt"]);
    XCTAssertEqualObjects(files[@"toFile"], [@"file" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects(files[@"toLater/file.txt"], [@"later" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects(files[@"after.txt"], [@"after" dataUsingEncoding:NSUTF8StringEncoding]);
}

- (void)testHardLinksOfTheOuterArchiveLeadEntriesOfANestedArchive {

    // the entry of the inner archive is written through the link of the outer one
    NSString *innerArchivePath = [self _archiveNamed:@"HardLinksNestedInner" withEntries:@[
        @[@"alias/new.txt", @"new"],
        @[@"innerLink", @"->", @"alias/seed.txt"],
        @[@"toLate", @"->", @"late.txt"],
    ]];
    NSString *archivePath = [self _archiveNamed:@"HardLinksNested" withEntries:@[
        @[@"real/seed.txt", @"seed"],
        @[@"alias", @"->", @"real"],
        @[@"sub/inner.zip", [NSData dataWithContentsOfFile:innerArchivePath]],
        @[@"late.txt", @"late"],
    ]];
    NSMutableArray<NSDictionary<NSString *, id> *> *filesWithAndWithoutHardLinks = [NSMutableArray array];
    for (NSNumber *withHardLinks in @[@NO, @YES]) {
        NSString *outputPath = [self _cachesPath:withHardLinks.boolValue ? @"HardLinksNestedHardLinks" : @"HardLinksNestedSymbolicLinks"];
        [[NSFileManager defaultManager] removeItemAtPath:outputPath error:nil];
        [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:withHardLinks.boolValue];
        NSError *error = nil;
        BOOL success = [SSZipArchive unzipFileAtPath:archivePath toDestination:outputPath preserveAttributes:YES overwrite:YES nestedZipLevel:1 password:nil error:&error delegate:nil progressHandler:nil completionHandler:nil];
        [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:NO];
        XCTAssertTrue(success, @"unzip failure (%@)", withHardLinks);
        XCTAssertNil(error);
        NSMutableDictionary<NSString *, id> *files = [NSMutableDictionary dictionary];
        [self _addFilesOfFolder:outputPath relativePath:@"" depth:0 toFiles:files];
        [filesWithAndWithoutHardLinks addObject:files];
    }
    NSDictionary<NSString *, id> *files = filesWithAndWithoutHardLinks[1];
    XCTAssertEqualObjects(files, filesWithAndWithoutHardLinks[0], @"hard links should give the same files as symbolic links");
    XCTAssertEqualObjects(files[@"sub/alias/new.txt"], [@"new" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertNil(files[@"sub/toLate"], @"there is no late.txt in sub");
    XCTAssertNil(files[@"sub/inner.zip"]);

    // an inner archive at the top of the outer one is unzipped into the same folder
    archivePath = [self _archiveNamed:@"HardLinksNestedTop" withEntries:@[
        @[@"real/seed.txt", @"seed"],
        @[@"alias", @"->", @"real"],
        @[@"inner.zip", [NSData dataWithContentsOfFile:innerArchivePath]],
        @[@"late.txt", @"late"],
    ]];
    [filesWithAndWithoutHardLinks removeAllObjects];
    for (NSNumber *withHardLinks in @[@NO, @YES]) {
        NSString *outputPath = [self _cachesPath:withHardLinks.boolValue ? @"HardLinksNestedTopHardLinks" : @"HardLinksNestedTopSymbolicLinks"];
        [[NSFileManager defaultManager] removeItemAtPath:outputPath error:nil];
        [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:withHardLinks.boolValue];
        NSError *error = nil;
        BOOL success = [SSZipArchive unzipFileAtPath:archivePath toDestination:outputPath preserveAttributes:YES overwrite:YES nestedZipLevel:1 password:nil error:&error delegate:nil progressHandler:nil completionHandler:nil];
        [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:NO];
        XCTAssertTrue(success, @"unzip failure (%@)", withHardLinks);
        XCTAssertNil(error);
        NSMutableDictionary<NSString *, id> *files = [NSMutableDictionary dictionary];
        [self _addFilesOfFolder:outputPath relativePath:@"" depth:0 toFiles:files];
        [filesWithAndWithoutHardLinks addObject:files];
    }
    files = filesWithAndWithoutHardLinks[1];
    XCTAssertEqualObjects(files, filesWithAndWithoutHardLinks[0], @"hard links should give the same files as symbolic links");
    XCTAssertEqualObjects(files[@"real/new.txt"], [@"new" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects(files[@"alias/new.txt"], [@"new" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects(files[@"innerLink"], [@"seed" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects(files[@"toLate"], [@"late" dataUsingEncoding:NSUTF8StringEncoding]);
}

- (void)testHardLinksLeadEntriesAtThePathOfALink {

    // a file at the path of a link is written to where the link leads, if the folder for it is there
    NSString *archivePath = [self _archiveNamed:@"HardLinksEntryAtLink" withEntries:@[
        @[@"folder/old.txt", @"old"],
        @[@"toOld", @"->", @"folder/old.txt"],
        @[@"toOld", @"new"],
        @[@"toNew", @"->", @"folder/new.txt"],
        @[@"toNew", @"created"],
        @[@"toNowhere", @"->", @"missing/file.txt"],
        @[@"toNowhere", @"lost"],
        @[@"toFolder", @"->", @"folder"],
        @[@"toFolder/", @""],
        @[@"toMissingFolder", @"->", @"other"],
        @[@"toMissingFolder/", @""],
        @[@"after.txt", @"after"],
    ]];
    NSDictionary<NSString *, id> *files = [self _filesOfArchiveUnzippedWithHardLinks:archivePath named:@"HardLinksEntryAtLink"];

    XCTAssertEqualObjects(files[@"folder/old.txt"], [@"new" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects(files[@"toOld"], [@"new" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects(files[@"folder/new.txt"], [@"created" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects(files[@"toNew"], [@"created" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertNil(files[@"missing"]);
    XCTAssertNil(files[@"other"]);
    XCTAssertEqualObjects(files[@"toFolder/old.txt"], [@"new" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects(files[@"after.txt"], [@"after" dataUsingEncoding:NSUTF8StringEncoding]);
}

- (void)testHardLinksKeepEarlierLinkWhenNotOverwriting {

    // without overwriting, the first of two links at one path stays
    NSString *archivePath = [self _archiveNamed:@"HardLinksNoOverwrite" withEntries:@[
        @[@"a.txt", @"a"],
        @[@"b.txt", @"b"],
        @[@"alias", @"->", @"a.txt"],
        @[@"alias", @"->", @"b.txt"],
        @[@"folder/file.txt", @"file"],
        @[@"toFolder", @"->", @"folder"],
        @[@"toFolder", @"->", @"a.txt"],
    ]];
    NSDictionary<NSString *, id> *files = [self _filesOfArchiveUnzippedWithHardLinks:archivePath named:@"HardLinksNoOverwrite" overwrite:NO];

    XCTAssertEqualObjects(files[@"alias"], [@"a" dataUsingEncoding:NSUTF8StringEncoding]);

    // with overwriting, the second one replaces it
    files = [self _filesOfArchiveUnzippedWithHardLinks:archivePath named:@"HardLinksNoOverwrite" overwrite:YES];
    XCTAssertEqualObjects(files[@"alias"], [@"b" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects(files[@"toFolder"], [@"a" dataUsingEncoding:NSUTF8StringEncoding]);

    // The first link also stays while its target is not there yet. (With symbolic links, the second link
    // cannot be created then, and the unzip fails.)
    archivePath = [self _archiveNamed:@"HardLinksNoOverwriteEarly" withEntries:@[
        @[@"b.txt", @"b"],
        @[@"alias", @"->", @"later.txt"],
        @[@"alias", @"->", @"b.txt"],
        @[@"later.txt", @"later"],
    ]];
    NSString *outputPath = [self _unzipArchive:archivePath named:@"HardLinksNoOverwriteEarly" withHardLinks:YES overwrite:NO];
    XCTAssertEqualObjects([[NSFileManager defaultManager] contentsAtPath:[outputPath stringByAppendingPathComponent:@"alias"]], [@"later" dataUsingEncoding:NSUTF8StringEncoding]);
}

- (void)testHardLinksForgetLinksInsideAFolderThatALinkReplaces {

    // the link "dir" replaces the folder "dir" and the link inside it
    NSString *archivePath = [self _archiveNamed:@"HardLinksReplacedFolder" withEntries:@[
        @[@"other/child.txt", @"child"],
        @[@"dir/child.txt", @"->", @"../missing.txt"],
        @[@"dir/sub/deep", @"->", @"../../other/child.txt"],
        @[@"dir", @"->", @"other"],
    ]];
    NSDictionary<NSString *, id> *files = [self _filesOfArchiveUnzippedWithHardLinks:archivePath named:@"HardLinksReplacedFolder"];

    XCTAssertEqualObjects(files[@"dir/child.txt"], [@"child" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertNil(files[@"dir/sub"]);
}

- (void)testHardLinksLeaveOutLinksThroughMissingFolders {

    // ".." only leads on from a folder that exists
    NSString *archivePath = [self _archiveNamed:@"HardLinksMissingFolder" withEntries:@[
        @[@"real.txt", @"real"],
        @[@"folder/inside.txt", @"inside"],
        @[@"throughMissing", @"->", @"missing/../real.txt"],
        @[@"throughFile", @"->", @"real.txt/../real.txt"],
        @[@"throughFolder", @"->", @"folder/../real.txt"],
        @[@"toFolder", @"->", @"folder"],
        @[@"throughLink", @"->", @"toFolder/../real.txt"],
        @[@"throughMissingInLink", @"->", @"toFolder/missing/../inside.txt"],
        // "/" or "/." at the end asks for a folder
        @[@"fileAsFolder", @"->", @"real.txt/."],
        @[@"fileWithSlash", @"->", @"real.txt/"],
        @[@"linkToFileAsFolder", @"->", @"throughFolder/."],
        @[@"folderWithDot", @"->", @"folder/."],
        @[@"folderWithSlash", @"->", @"folder/"],
        @[@"linkToFolderWithSlash", @"->", @"toFolder/"],
    ]];
    NSDictionary<NSString *, id> *files = [self _filesOfArchiveUnzippedWithHardLinks:archivePath named:@"HardLinksMissingFolder"];

    XCTAssertNil(files[@"throughMissing"]);
    XCTAssertNil(files[@"throughFile"]);
    XCTAssertNil(files[@"throughMissingInLink"]);
    XCTAssertNil(files[@"fileAsFolder"]);
    XCTAssertNil(files[@"fileWithSlash"]);
    XCTAssertNil(files[@"linkToFileAsFolder"]);
    for (NSString *name in @[@"folderWithDot", @"folderWithSlash", @"linkToFolderWithSlash"]) {
        XCTAssertEqualObjects(files[[name stringByAppendingPathComponent:@"inside.txt"]], [@"inside" dataUsingEncoding:NSUTF8StringEncoding], @"%@", name);
    }
    XCTAssertEqualObjects(files[@"throughFolder"], [@"real" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects(files[@"throughLink"], [@"real" dataUsingEncoding:NSUTF8StringEncoding]);
}

- (void)testHardLinksKeepFolderLinkBetweenFoldersThatContainEachOther {

    // "a" and "b" hold a link to each other, and so do "c" and "d". The link from "b" to "c" is not one of them.
    NSString *archivePath = [self _archiveNamed:@"HardLinksBetweenLoops" withEntries:@[
        @[@"a/1.txt", @"1"], @[@"b/2.txt", @"2"], @[@"c/3.txt", @"3"], @[@"d/4.txt", @"4"],
        @[@"a/toB", @"->", @"../b"],
        @[@"b/toA", @"->", @"../a"],
        @[@"c/toD", @"->", @"../d"],
        @[@"d/toC", @"->", @"../c"],
        @[@"b/toC", @"->", @"../c"],
        @[@"toB", @"->", @"b"],
    ]];
    NSString *outputPath = [self _unzipArchive:archivePath named:@"HardLinksBetweenLoops" withHardLinks:YES];
    NSFileManager *fileManager = [NSFileManager defaultManager];

    for (NSString *name in @[@"a/toB", @"b/toA", @"c/toD", @"d/toC", @"b/toC/toD", @"toB/toA", @"toB/toC/toD"]) {
        XCTAssertNil([fileManager attributesOfItemAtPath:[outputPath stringByAppendingPathComponent:name] error:nil], @"%@ should be left out", name);
    }
    for (NSString *name in @[@"b/toC/3.txt", @"toB/toC/3.txt"]) {
        XCTAssertEqualObjects([fileManager contentsAtPath:[outputPath stringByAppendingPathComponent:name]], [@"3" dataUsingEncoding:NSUTF8StringEncoding], @"%@", name);
    }
    XCTAssertEqualObjects([fileManager contentsAtPath:[outputPath stringByAppendingPathComponent:@"toB/2.txt"]], [@"2" dataUsingEncoding:NSUTF8StringEncoding]);
}

- (void)testHardLinksForLongLinkChainAreCreatedQuickly {

    // took 336 s for 1000 links when every link waited for the one before it, with a rising cost per link
    NSUInteger count = 500;
    NSMutableArray<NSArray<NSString *> *> *entries = [NSMutableArray arrayWithObject:@[@"target.txt", @"target"]];
    for (NSUInteger index = 0; index < count; index++) {
        NSString *target = index == 0 ? @"target.txt" : [NSString stringWithFormat:@"link%04lu", (unsigned long)(index - 1)];
        [entries addObject:@[[NSString stringWithFormat:@"link%04lu", (unsigned long)index], @"->", target]];
    }
    NSString *archivePath = [self _archiveNamed:@"HardLinksLongChain" withEntries:entries];

    NSDate *start = [NSDate date];
    [self _unzipArchive:archivePath named:@"HardLinksLongChainTimed" withHardLinks:YES];
    NSTimeInterval duration = -[start timeIntervalSinceNow];
    XCTAssertLessThan(duration, 10, @"unzipping %lu links took %.1f s", (unsigned long)count, duration);

    // the file system follows 32 symbolic links at most, so only the start of the chain can be opened
    NSDictionary<NSString *, id> *files = [self _filesOfArchiveUnzippedWithHardLinks:archivePath named:@"HardLinksLongChain"];
    XCTAssertEqualObjects(files[@"link0000"], [@"target" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertEqualObjects(files[@"link0020"], [@"target" dataUsingEncoding:NSUTF8StringEncoding]);
    XCTAssertNil(files[@"link0499"]);
}

#pragma mark - Hard link helpers

/// Writes an archive with the given entries in their order: @[name, content] is a file, @[name, @"->", target] a symbolic link.
- (NSString *)_archiveNamed:(NSString *)name withEntries:(NSArray<NSArray *> *)entries {
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSString *folder = [self _cachesPath:[name stringByAppendingString:@"Archive"]];
    NSString *archivePath = [folder stringByAppendingPathComponent:@"archive.zip"];
    NSString *linkPath = [folder stringByAppendingPathComponent:@"link"];
    [fileManager removeItemAtPath:archivePath error:nil];

    SSZipArchive *archive = [[SSZipArchive alloc] initWithPath:archivePath];
    XCTAssertTrue([archive open]);
    for (NSArray *entry in entries) {
        if (entry.count == 3) {
            unlink(linkPath.fileSystemRepresentation);
            // symlink() keeps the target as it is, also with "/" at its end
            XCTAssertEqual(symlink(((NSString *)entry[2]).UTF8String, linkPath.fileSystemRepresentation), 0);
            XCTAssertTrue([archive writeSymlinkFileAtPath:linkPath withFileName:entry[0] compressionLevel:-1 password:nil AES:NO], @"%@", entry[0]);
        } else {
            id content = entry[1];
            NSData *data = [content isKindOfClass:[NSData class]] ? content : [content dataUsingEncoding:NSUTF8StringEncoding];
            XCTAssertTrue([archive writeData:data filename:entry[0] withPassword:nil], @"%@", entry[0]);
        }
    }
    unlink(linkPath.fileSystemRepresentation);
    XCTAssertTrue([archive close]);
    return archivePath;
}

/// Unzips into an empty folder, with symbolic links or with hard links in their place.
- (NSString *)_unzipArchive:(NSString *)archivePath named:(NSString *)name withHardLinks:(BOOL)withHardLinks {
    return [self _unzipArchive:archivePath named:name withHardLinks:withHardLinks overwrite:YES];
}

- (NSString *)_unzipArchive:(NSString *)archivePath named:(NSString *)name withHardLinks:(BOOL)withHardLinks overwrite:(BOOL)overwrite {
    NSString *outputPath = [self _cachesPath:[name stringByAppendingString:withHardLinks ? @"HardLinks" : @"SymbolicLinks"]];
    [[NSFileManager defaultManager] removeItemAtPath:outputPath error:nil];

    [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:withHardLinks];
    NSError *error = nil;
    BOOL success = [SSZipArchive unzipFileAtPath:archivePath toDestination:outputPath overwrite:overwrite password:nil error:&error];
    [SSZipArchive _setAlwaysCreatesHardLinksInsteadOfSymbolicLinks:NO];
    XCTAssertTrue(success, @"unzip failure (%@)", withHardLinks ? @"hard links" : @"symbolic links");
    XCTAssertNil(error);
    return outputPath;
}

/// Unzips the archive with hard links and with symbolic links, expects the same files in both folders
/// and returns them: relative path to content, as the file system resolves the paths.
- (NSDictionary<NSString *, id> *)_filesOfArchiveUnzippedWithHardLinks:(NSString *)archivePath named:(NSString *)name {
    return [self _filesOfArchiveUnzippedWithHardLinks:archivePath named:name overwrite:YES];
}

- (NSDictionary<NSString *, id> *)_filesOfArchiveUnzippedWithHardLinks:(NSString *)archivePath named:(NSString *)name overwrite:(BOOL)overwrite {
    NSMutableDictionary<NSString *, id> *withSymbolicLinks = [NSMutableDictionary dictionary];
    [self _addFilesOfFolder:[self _unzipArchive:archivePath named:name withHardLinks:NO overwrite:overwrite] relativePath:@"" depth:0 toFiles:withSymbolicLinks];
    NSMutableDictionary<NSString *, id> *withHardLinks = [NSMutableDictionary dictionary];
    NSString *hardLinksPath = [self _unzipArchive:archivePath named:name withHardLinks:YES overwrite:overwrite];
    [self _addFilesOfFolder:hardLinksPath relativePath:@"" depth:0 toFiles:withHardLinks];

    XCTAssertGreaterThan(withSymbolicLinks.count, (NSUInteger)0);
    XCTAssertEqualObjects(withHardLinks, withSymbolicLinks, @"hard links should give the same files as symbolic links");
    for (NSString *path in [[NSFileManager defaultManager] subpathsAtPath:hardLinksPath]) {
        NSDictionary *attributes = [[NSFileManager defaultManager] attributesOfItemAtPath:[hardLinksPath stringByAppendingPathComponent:path] error:nil];
        XCTAssertNotEqualObjects(attributes[NSFileType], NSFileTypeSymbolicLink, @"%@", path);
    }
    return withHardLinks;
}

- (void)_addFilesOfFolder:(NSString *)folder relativePath:(NSString *)relativePath depth:(NSUInteger)depth toFiles:(NSMutableDictionary<NSString *, id> *)files {
    NSFileManager *fileManager = [NSFileManager defaultManager];
    for (NSString *name in [fileManager contentsOfDirectoryAtPath:folder error:nil]) {
        NSString *path = [folder stringByAppendingPathComponent:name];
        NSString *relative = relativePath.length ? [relativePath stringByAppendingPathComponent:name] : name;
        BOOL isDirectory = NO;
        if (![fileManager fileExistsAtPath:path isDirectory:&isDirectory]) {
            continue; // a link without target or a loop of links
        }
        if (isDirectory) {
            files[relative] = @"folder";
            if (depth < 8) {
                [self _addFilesOfFolder:path relativePath:relative depth:depth + 1 toFiles:files];
            }
        } else {
            files[relative] = [fileManager contentsAtPath:path] ?: [NSData data];
        }
    }
}

#endif

- (void)testUnzippingWithUnicodeFilenameInside {

    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"Unicode" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"Unicode"];

    id<SSZipArchiveDelegate> delegate = [ProgressDelegate new];
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath delegate:delegate];
    XCTAssertTrue(success, @"unzip failure");
    
    bool unicodeFilenameWasExtracted = [[NSFileManager defaultManager] fileExistsAtPath:[outputPath stringByAppendingPathComponent:@"Accént.txt"]];

    bool unicodeFolderWasExtracted = [[NSFileManager defaultManager] fileExistsAtPath:[outputPath stringByAppendingPathComponent:@"Fólder/Nothing.txt"]];

    XCTAssertTrue(unicodeFilenameWasExtracted, @"Files with filenames in unicode should be extracted properly.");
    XCTAssertTrue(unicodeFolderWasExtracted, @"Folders with names in unicode should be extracted propertly.");
}

/// Issue #507
- (void)testZippingWithUnicodeFilenameInside {
    
    NSString *workPath = [self _cachesPath:@"UnicodeZipping"];
    NSString *filePath = [workPath stringByAppendingPathComponent:@"17 What I’ve Been Looking For.pdf"];
    NSString *zipPath = [workPath stringByAppendingPathComponent:@"UnicodeZipping.zip"];
    [[NSFileManager defaultManager] createFileAtPath:filePath contents:nil attributes:nil];
    
    BOOL success = [SSZipArchive createZipFileAtPath:zipPath withFilesAtPaths:@[filePath]];
    XCTAssertTrue(success, @"zip failure");
    
    [[NSFileManager defaultManager] removeItemAtPath:filePath error:nil];
    success = [SSZipArchive unzipFileAtPath:zipPath toDestination:workPath delegate:nil];
    XCTAssertTrue(success, @"unzip failure");
    
    bool unicodeFilenameWasExtracted = [[NSFileManager defaultManager] fileExistsAtPath:filePath];
    XCTAssertTrue(unicodeFilenameWasExtracted, @"Files with filenames in unicode should be extracted properly.");
}

- (void)testZippingEmptyArchive {
    
    NSString *inputPath = [self _cachesPath:@"Empty"];
    XCTAssert(![[NSFileManager defaultManager] enumeratorAtPath:inputPath].nextObject, @"The Empty cache folder should always be empty.");
    NSString *outputPath = [self _cachesPath:@"Zipped"];
    NSString *zipPath = [outputPath stringByAppendingPathComponent:@"Empty.zip"];
    NSString *zipPath2 = [outputPath stringByAppendingPathComponent:@"EmptyWithParentDirectory.zip"];
    
    BOOL success = [SSZipArchive createZipFileAtPath:zipPath withContentsOfDirectory:inputPath keepParentDirectory:NO];
    XCTAssertTrue(success, @"create zip failure");
    success = [SSZipArchive createZipFileAtPath:zipPath2 withContentsOfDirectory:inputPath keepParentDirectory:YES];
    XCTAssertTrue(success, @"create zip failure");
    long long fileSize = [[[NSFileManager defaultManager] attributesOfItemAtPath:zipPath error:nil][NSFileSize] longLongValue];
    long long fileSize2 = [[[NSFileManager defaultManager] attributesOfItemAtPath:zipPath2 error:nil][NSFileSize] longLongValue];
    XCTAssert(fileSize < fileSize2, @"keepParentDirectory should produce a strictly bigger archive.");
}

/// <https://github.com/ZipArchive/ZipArchive/issues/621>
- (void)testZippingNonDirectoryWithContentsOfDirectory {
    NSString *inputPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"TestArchive" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"ZippingNonDirectory"];
    NSString *zipPath = [outputPath stringByAppendingPathComponent:@"ZippingNonDirectory.zip"];

    BOOL success = [SSZipArchive createZipFileAtPath:zipPath withContentsOfDirectory:inputPath];
    XCTAssertTrue(!success, @"create zip success");
}

/// Using `keepParentDirectory:YES`
- (void)testZippingAndUnzippingEmptyDirectoryWithPassword {
    
    NSString *inputPath = [self _cachesPath:@"Empty"];
    XCTAssert(![[NSFileManager defaultManager] enumeratorAtPath:inputPath].nextObject, @"The Empty cache folder should always be empty.");
    NSString *outputPath = [self _cachesPath:@"Zipped"];
    NSString *zipPath = [outputPath stringByAppendingPathComponent:@"EmptyWithParentDirectory.zip"];
    
    BOOL success = [SSZipArchive createZipFileAtPath:zipPath withContentsOfDirectory:inputPath keepParentDirectory:YES withPassword:@"password"];
    XCTAssertTrue(success, @"create zip failure");
    
    outputPath = [self _cachesPath:@"EmptyOutput"];
    
    // unzipping a directory doesn't require a password
    id<SSZipArchiveDelegate> delegate = [ProgressDelegate new];
    success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath overwrite:YES password:nil error:nil delegate:delegate];
    XCTAssertTrue(success, @"unzip failure");

    NSString *emptyPath = [outputPath stringByAppendingPathComponent:@"Empty"];
    BOOL isDirectory;
    XCTAssertTrue([[NSFileManager defaultManager] fileExistsAtPath:emptyPath isDirectory:&isDirectory], @"Empty unzipped");
    XCTAssertTrue(isDirectory, @"Empty is a directory");
}

/// Using `withFilesAtPaths:`
- (void)testZippingAndUnzippingEmptyDirectoryWithFilesAtPaths {

    NSString *inputPath = [self _cachesPath:@"EmptyWithSubdirectory"];
    NSString *emptySubdirectory = [inputPath stringByAppendingPathComponent:@"Empty"];
    BOOL success = [[NSFileManager defaultManager] createDirectoryAtPath:emptySubdirectory withIntermediateDirectories:YES attributes:nil error:NULL];
    XCTAssertTrue(success, @"create folder failure");

    // zipping files
    NSString *outputPath = [self _cachesPath:@"Zipped"];
    NSString *zipPath = [outputPath stringByAppendingPathComponent:@"EmptyWithSubdirectory.zip"];
    success = [SSZipArchive createZipFileAtPath:zipPath withFilesAtPaths:@[emptySubdirectory]];
    XCTAssertTrue(success, @"create zip failure");

    // unzipping files
    outputPath = [self _cachesPath:@"EmptyWithSubdirectoryOutput"];
    id<SSZipArchiveDelegate> delegate = [ProgressDelegate new];
    success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath overwrite:YES password:nil error:nil delegate:delegate];
    XCTAssertTrue(success, @"unzip failure");

    NSString *emptyPath = [outputPath stringByAppendingPathComponent:@"Empty"];
    BOOL isDirectory;
    XCTAssertTrue([[NSFileManager defaultManager] fileExistsAtPath:emptyPath isDirectory:&isDirectory], @"Empty unzipped");
    XCTAssertTrue(isDirectory, @"Empty is a directory");
}

- (void)testUnzippingEmptyArchive {
    
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"Empty" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"Empty"];
    
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath delegate:nil];
    XCTAssertTrue(success, @"unzip failure");
}

- (void)testZippingAndUnzippingForDate {

    // use extracted files from [-testUnzipping]
    [self testUnzipping];
    NSString *inputPath = [self _cachesPath:@"Regular"];
    NSArray *inputPaths = @[[inputPath stringByAppendingPathComponent:@"Readme.markdown"]];

    NSDictionary *originalFileAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:[inputPath stringByAppendingPathComponent:@"Readme.markdown"] error:nil];

    NSString *outputPath = [self _cachesPath:@"ZippedDate"];
    NSString *archivePath = [outputPath stringByAppendingPathComponent:@"CreatedArchive.zip"];

    BOOL success = [SSZipArchive createZipFileAtPath:archivePath withFilesAtPaths:inputPaths];
    XCTAssertTrue(success, @"create zip failure");
    id<SSZipArchiveDelegate> delegate = [ProgressDelegate new];
    success = [SSZipArchive unzipFileAtPath:archivePath toDestination:outputPath delegate:delegate];
    XCTAssertTrue(success, @"unzip failure");

    NSDictionary *createdFileAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:[outputPath stringByAppendingPathComponent:@"Readme.markdown"] error:nil];

    XCTAssertEqualObjects(originalFileAttributes[NSFileCreationDate], createdFileAttributes[@"NSFileCreationDate"], @"Original file creationDate should match created one");
}


- (void)testZippingAndUnzippingForPermissions {
    // File we're going to test permissions on before and after zipping
    NSString *targetFile = @"/Contents/MacOS/TestProject";


    /********** Zipping ********/

    // The .app file we're going to zip up
    NSString *inputFile = [[NSBundle bundleForClass: [self class]] pathForResource:@"PermissionsTestApp" ofType:@"app"];

    // The path to the target file in the app before zipping
    NSString *targetFilePreZipPath = [inputFile stringByAppendingPathComponent:targetFile];

    // Atribtues for the target file before zipping
    NSDictionary *preZipAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:targetFilePreZipPath error:nil];

    // Directory to output our created zip file
    NSString *outputDir = [self _cachesPath:@"PermissionsTest"];
    // The path to where the archive shall be created
    NSString *archivePath = [outputDir stringByAppendingPathComponent:@"TestAppArchive.zip"];

    // Create the zip file using the contents of the .app file as the input
    BOOL success = [SSZipArchive createZipFileAtPath:archivePath withContentsOfDirectory:inputFile];
    XCTAssertTrue(success, @"create zip failure");

    /********** Un-zipping *******/

    // Using this newly created zip file, unzip it
    success = [SSZipArchive unzipFileAtPath:archivePath toDestination:outputDir];
    XCTAssertTrue(success, @"unzip failure");
    
    // Get the path to the target file after unzipping
    NSString *targetFilePath = [outputDir stringByAppendingPathComponent:@"/Contents/MacOS/TestProject"];

    // Get the file attributes of the target file following the unzipping
    NSDictionary *fileAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:targetFilePath error:nil];

    
    NSInteger permissions = ((NSNumber *)fileAttributes[NSFilePosixPermissions]).longValue;
    NSInteger preZipPermissions = ((NSNumber *)preZipAttributes[NSFilePosixPermissions]).longValue;

    // Compare the value of the permissions attribute to assert equality
    XCTAssertEqual(permissions, preZipPermissions, @"File permissions should be retained during compression and de-compression");
}

- (void)testUnzippingWithCancel {
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"TestArchive" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"Cancel1"];

    CancelDelegate *delegate = [[CancelDelegate alloc] init];
    delegate.numFilesToUnzip = 1;

    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath delegate:delegate];
    XCTAssertFalse(success);
    XCTAssertEqual(delegate.numFilesUnzipped, 1);
    XCTAssertFalse(delegate.didUnzipArchive);
    XCTAssertNotEqual(delegate.loaded, delegate.total);

    outputPath = [self _cachesPath:@"Cancel2"];

    delegate = [[CancelDelegate alloc] init];
    delegate.numFilesToUnzip = 1000;

    success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath delegate:delegate];
    XCTAssertTrue(success, @"unzip failure");
    XCTAssertEqual(delegate.numFilesUnzipped, 2);
    XCTAssertTrue(delegate.didUnzipArchive);
    XCTAssertEqual(delegate.loaded, delegate.total);
}

// Commented out to avoid checking in several gig file into the repository. Simply add a file named
// `LargeArchive.zip` to the project and uncomment out these lines to test.
//
//- (void)testUnzippingLargeFiles {
//    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"LargeArchive" ofType:@"zip"];
//    NSString *outputPath = [self _cachesPath:@"Large"];
//
//    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath];
//    XCTAssertTrue(success, @"unzip failure");
//}

- (void)testShouldProvidePathOfUnzippedFileInDelegateCallback {
    CollectingDelegate *collector = [CollectingDelegate new];
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"TestArchive" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"Regular"];
    
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath delegate:collector];
    XCTAssertTrue(success, @"unzip failure");
    
    XCTAssertEqualObjects(collector.files[0], [outputPath stringByAppendingString:@"/LICENSE"]);
    XCTAssertEqualObjects(collector.files[1], [outputPath stringByAppendingString:@"/Readme.markdown"]);
}

- (void)testUnzippingFileWithPathTraversalName {
    
    // This zip archive contains a file titled '../../../../../../../../../../..//tmp/test.txt'. SSZipArchive should
    // ignore the path traversing and write the file to "tmp/test.txt"
    NSString *zipPath = [[NSBundle bundleForClass:[self class]] pathForResource:@"PathTraversal" ofType:@"zip"];
    NSString *outputPath = [self _cachesPath:@"Traversal"];
    
    id<SSZipArchiveDelegate> delegate = [ProgressDelegate new];
    BOOL success = [SSZipArchive unzipFileAtPath:zipPath toDestination:outputPath delegate:delegate];
    XCTAssertTrue(success, @"unzip failure");
    
    NSString *expectedFile = [outputPath stringByAppendingPathComponent:@"tmp/test.txt"];
    BOOL fileExists = [[NSFileManager defaultManager] fileExistsAtPath:expectedFile];
    
    XCTAssertTrue(fileExists, @"Path traversal characters should not be followed when unarchiving a file");
}

- (void)testPathSanitation {
    NSDictionary<NSString *, NSString *> *tests =
    @{
      // path traversal
      @"../../../../../../../../../../../tmp/test.txt": @"tmp/test.txt",
      // path traversal, Windows style
      @"..\\..\\..\\..\\..\\..\\..\\..\\..\\..\\..\\tmp\\test.txt": @"tmp/test.txt",
      // relative path
      @"a/b/../c.txt": @"a/c.txt",
      // path traversal with slash (#680)
      @"/..": @"",
      // path traversal without slash
      @"..": @"",
      // permissions override
      @"./": @"",
      @".": @"",
      // unicode and spaces in folder name and file name
      @"example/../à: 𝚨 󌞑/你 好.txt": @"à: 𝚨 󌞑/你 好.txt",
      // unicode that looks like '.' or '/' in ascii decomposition
      @"a/ğ/../b": @"a/b",
      @"a/⸮/b/.ⸯ/c/⼮./d": @"a/⸮/b/.ⸯ/c/⼮./d",
      // scheme in name
      @"file:a/../../../usr/bin": @"usr/bin",
      };
    for (NSString *str in tests) {
        //NSLog(@"%@", str);
        XCTAssertTrue([tests[str] isEqualToString:[str _sanitizedPath]], @"Path should be sanitized for traversal");
    }
}

// This tests whether the payload size of the zip file containing 4.8Gb of files with compression 0 is correct,
// and creates a zip file containing 240 20Mb sized files with multiple compression levels. It then unpacks the file and checks whether
// the same number of files is present in the unpacked folder.
- (void)testPayloadSizeCorrectAndUnpackFileNo {
    long long int iterations = 240;
    NSString *unpackPath = [self _cachesPath:@"Unpacked/testFile"];
    NSNumber *goldenSize = [NSNumber numberWithLongLong:iterations * twentyMB];
    NSData *data = [self get20MbNSData];
    NSString *filenName = @"TestFile.zip";
    NSString *filePath = [NSString stringWithFormat:@"%@%@", [self _cachesPath:@""], filenName];
    NSString *password = @"TestPW";
    
    SSZipArchive *archive = [[SSZipArchive alloc] initWithPath:filePath];
    [archive open];
    
    for (int i = 0; i < iterations; i++) {
        NSString *fileName = [NSString stringWithFormat:@"File_%i", i];
        [archive writeData:data filename:fileName compressionLevel:0 password:password AES:true];
    }
    
    bool close = [archive close];
    
    NSNumber *fileSize = [SSZipArchive payloadSizeForArchiveAtPath:filePath error:nil];
    
    XCTAssertTrue(close, "Should be able to close the archive.");
    XCTAssertTrue(fileSize.longLongValue == goldenSize.longLongValue,
                  "Payload size should be equal to the sum of the size of all files included.");
    
    [SSZipArchive unzipFileAtPath:filePath toDestination:unpackPath overwrite:true password:password error:nil];
    long int noFiles = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:unpackPath error:nil].count;
    
    XCTAssertTrue(iterations == noFiles, "All files should be present in the exported directory");
}

- (void)testSymlinkZippingWithFilesAtPaths {
    NSString *outputDir = [self _cachesPath:@"ZippingSymlinkWithFilesAtPaths"];

    //directory
    NSString *directory = [outputDir stringByAppendingPathComponent:@"directory"];
    BOOL success = [[NSFileManager defaultManager] createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:NULL];
    XCTAssertTrue(success);

    //write real file
    NSString *realFilePath = [directory stringByAppendingPathComponent:@"originfile"];
    success = [@"Hello World!" writeToFile:realFilePath atomically:NO encoding:NSUTF8StringEncoding error:NULL];
    XCTAssertTrue(success);

    //create symlink to real file
    NSString *symlinkPath = [directory stringByAppendingPathComponent:@"linkfile"];
    success = [[NSFileManager defaultManager] createSymbolicLinkAtPath:symlinkPath withDestinationPath:realFilePath error:NULL];
    XCTAssertTrue(success);

    NSArray *files = @[realFilePath,symlinkPath];

    //zipping
    NSString *archivePath = [outputDir stringByAppendingPathComponent:@"SymlinkZippingWithFilesAtPaths.zip"];
    success = [SSZipArchive createZipFileAtPath:archivePath withFilesAtPaths:files withPassword:nil keepSymlinks:YES];
    XCTAssertTrue(success);
        
    //remove files in directory dir, to make sure what we check is unzipped
    success = [[NSFileManager defaultManager] removeItemAtPath:directory error:NULL];
    XCTAssertTrue(success);
    success = [[NSFileManager defaultManager] createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:NULL];
    XCTAssertTrue(success);

    //unzip
    success = [SSZipArchive unzipFileAtPath:archivePath toDestination:directory];
    XCTAssertTrue(success);
    
    //check if it's still a symlink
    NSDictionary *attr = [[NSFileManager defaultManager] attributesOfItemAtPath:symlinkPath error:NULL];
    NSString *fileType = attr[NSFileType];
    XCTAssertTrue([fileType isEqualToString:NSFileTypeSymbolicLink]);

    //check symlink points correctly
    NSString *realFilePathUnzip = [[NSFileManager defaultManager] destinationOfSymbolicLinkAtPath:symlinkPath error:NULL];
    XCTAssertEqualObjects(realFilePath, realFilePathUnzip);
}

- (void)testSymlinkZippingWithContentsOfDirectory {
    NSString *outputDir = [self _cachesPath:@"ZippingSymlinkWithContentsOfDirectory"];

    //directory
    NSString *directory = [outputDir stringByAppendingPathComponent:@"directory"];
    BOOL success = [[NSFileManager defaultManager] createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:NULL];
    XCTAssertTrue(success);

    //write real file
    NSString *realFilePath = [directory stringByAppendingPathComponent:@"origin"];
    success = [@"Hello World!" writeToFile:realFilePath atomically:NO encoding:NSUTF8StringEncoding error:NULL];
    XCTAssertTrue(success);

    //create symlink to real file
    NSString *symlinkPath = [directory stringByAppendingPathComponent:@"link"];
    success = [[NSFileManager defaultManager] createSymbolicLinkAtPath:symlinkPath withDestinationPath:realFilePath error:NULL];
    XCTAssertTrue(success);

    //zipping
    NSString *archivePath = [outputDir stringByAppendingPathComponent:@"SymlinkZippingWithContentsOfDirectory.zip"];
    success = [SSZipArchive createZipFileAtPath:archivePath
                       withContentsOfDirectory:directory
                           keepParentDirectory:NO
                              compressionLevel:-1
                                      password:nil
                                           AES:YES
                               progressHandler:nil
                                  keepSymlinks:YES];
    XCTAssertTrue(success);
        
    //remove files in directory dir, to make sure what we check is unzipped
    success = [[NSFileManager defaultManager] removeItemAtPath:directory error:NULL];
    XCTAssertTrue(success);
    success = [[NSFileManager defaultManager] createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:NULL];
    XCTAssertTrue(success);

    //unzip
    success = [SSZipArchive unzipFileAtPath:archivePath toDestination:directory];
    XCTAssertTrue(success);
    
    //check if it's still a symlink
    NSDictionary *attr = [[NSFileManager defaultManager] attributesOfItemAtPath:symlinkPath error:NULL];
    NSString *fileType = attr[NSFileType];
    XCTAssertTrue([fileType isEqualToString:NSFileTypeSymbolicLink]);

    //check symlink points correctly
    NSString *realFilePathUnzip = [[NSFileManager defaultManager] destinationOfSymbolicLinkAtPath:symlinkPath error:NULL];
    XCTAssertEqualObjects(realFilePath, realFilePathUnzip);
}



#pragma mark - Private

// Returns 20Mb of data
-(NSData*)get20MbNSData {
    NSMutableData* theData = [NSMutableData dataWithCapacity:twentyMB];
    for (long long int i = 0; i < twentyMB/4; i++) {
        u_int32_t randomBits = arc4random();
        [theData appendBytes:(void *)&randomBits length:4];
    }
    return theData;
}


- (NSString *)_cachesPath:(NSString *)directory {
    NSString *path = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).lastObject
                      stringByAppendingPathComponent:@"com.samsoffes.ssziparchive.tests"];
    if (directory) {
        path = [path stringByAppendingPathComponent:directory];
    }

    BOOL success = [[NSFileManager defaultManager] createDirectoryAtPath:path withIntermediateDirectories:YES attributes:nil error:nil];
    XCTAssertTrue(success, @"%@", path);

    return path;
}


- (NSString *)_calculateSHA256Hash:(NSData *)data {
    
    uint8_t digest[CC_SHA256_DIGEST_LENGTH];

    CC_SHA256(data.bytes, (CC_LONG) data.length, digest);

    //convert the SHA hash to a string
    
    NSMutableString* ms = [NSMutableString stringWithCapacity:CC_SHA256_DIGEST_LENGTH];
    
    for(int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) {
        [ms appendFormat:@"%02x", digest[i]];
    }

    return [ms copy];

}
@end
