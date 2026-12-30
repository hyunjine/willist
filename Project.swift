import ProjectDescription

// MARK: - Constants

let appName = "Willist"
let bundleIdPrefix = "com.hyunjine.willist"
let deploymentTargets: DeploymentTargets = .iOS("26.0")

/// 앱과 공유 확장이 저장소를 함께 쓰는 App Group. `SharedStore.appGroup` 과 같아야 한다.
let entitlements: Entitlements = .dictionary([
    "com.apple.security.application-groups": ["group.com.hyunjine.willist"],
])

// MARK: - Settings

// 버전 (MARKETING_VERSION · CURRENT_PROJECT_VERSION) 은 Configs/Version.xcconfig 에만 둔다.
// base 에 같은 키를 넣으면 xcconfig 보다 우선하니 넣지 않는다.
let versionXcconfig: Path = "Configs/Version.xcconfig"

let baseSettings: SettingsDictionary = [
    "SWIFT_VERSION": "6.0",
    "SWIFT_DEFAULT_ACTOR_ISOLATION": "MainActor",
    "SWIFT_APPROACHABLE_CONCURRENCY": "YES",
    "SWIFT_STRICT_CONCURRENCY": "complete",
    "DEVELOPMENT_TEAM": "YCCX589JXZ",
    "CODE_SIGN_STYLE": "Automatic",
    "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
    "TARGETED_DEVICE_FAMILY": "1",
]

// MARK: - Targets

/// 공유 목록에 willist 를 보여줄 조건. 첨부 중에 웹 주소나 글자가 하나라도 있으면 이미지가 섞여 있어도 보여준다.
/// "상품명 + 링크" 를 글자로만 주는 앱이 있어 글자도 받는다. 사진이나 파일만 공유할 때는 보여주지 않는다.
/// (키를 나열하는 방식은 적지 않은 종류가 하나만 섞여도 숨겨서 쓰지 않는다)
let shareActivationRule = """
SUBQUERY(extensionItems, $item, SUBQUERY($item.attachments, $attachment, \
(ANY $attachment.registeredTypeIdentifiers UTI-CONFORMS-TO "public.url" \
OR ANY $attachment.registeredTypeIdentifiers UTI-CONFORMS-TO "public.plain-text" \
OR ANY $attachment.registeredTypeIdentifiers UTI-EQUALS "public.text") \
AND NOT (ANY $attachment.registeredTypeIdentifiers UTI-CONFORMS-TO "public.file-url")\
).@count > 0).@count > 0
"""

/// 다른 앱의 공유 목록에서 링크를 저장하는 확장.
let share = Target.target(
    name: "\(appName)Share",
    destinations: [.iPhone],
    product: .appExtension,
    bundleId: "\(bundleIdPrefix).share",
    deploymentTargets: deploymentTargets,
    infoPlist: .extendingDefault(with: [
        "CFBundleShortVersionString": "$(MARKETING_VERSION)",
        "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
        "CFBundleDisplayName": "willist",
        "NSAppTransportSecurity": ["NSAllowsArbitraryLoadsInWebContent": true],
        "NSExtension": [
            "NSExtensionPointIdentifier": "com.apple.share-services",
            "NSExtensionPrincipalClass": "$(PRODUCT_MODULE_NAME).ShareViewController",
            "NSExtensionAttributes": [
                "NSExtensionActivationRule": .string(shareActivationRule),
            ],
        ],
    ]),
    sources: ["WillistShare/Sources/**", "Shared/**"],
    entitlements: entitlements,
    settings: .settings(base: ["APPLICATION_EXTENSION_API_ONLY": "YES"])
)

let app = Target.target(
    name: appName,
    destinations: [.iPhone],
    product: .app,
    bundleId: bundleIdPrefix,
    deploymentTargets: deploymentTargets,
    infoPlist: .extendingDefault(with: [
        "CFBundleShortVersionString": "$(MARKETING_VERSION)",
        "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
        "CFBundleDisplayName": "willist",
        // http:// 링크도 썸네일을 가져온다. 웹 콘텐츠에만 허용하고 앱의 직접 통신은 막아 둔다.
        "NSAppTransportSecurity": ["NSAllowsArbitraryLoadsInWebContent": true],
        "UILaunchScreen": [:],
        "UISupportedInterfaceOrientations": ["UIInterfaceOrientationPortrait"],
    ]),
    sources: ["Willist/Sources/**", "Shared/**"],
    resources: ["Willist/Resources/**"],
    entitlements: entitlements,
    dependencies: [.target(name: share.name)]
)

let tests = Target.target(
    name: "\(appName)Tests",
    destinations: [.iPhone],
    product: .unitTests,
    bundleId: "\(bundleIdPrefix).tests",
    deploymentTargets: deploymentTargets,
    infoPlist: .default,
    sources: ["WillistTests/**"],
    dependencies: [.target(name: appName)]
)

// MARK: - Project

let project = Project(
    name: appName,
    options: .options(
        defaultKnownRegions: ["ko", "en"],
        developmentRegion: "ko"
    ),
    settings: .settings(
        base: baseSettings,
        configurations: [
            .debug(name: .debug, xcconfig: versionXcconfig),
            .release(name: .release, xcconfig: versionXcconfig),
        ]
    ),
    targets: [app, share, tests]
)
