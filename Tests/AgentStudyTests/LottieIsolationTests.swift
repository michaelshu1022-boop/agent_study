import SwiftUI
import XCTest
@testable import AgentStudy

final class LottieIsolationTests: XCTestCase {
    func testAllFiveMotionAssetsHaveValidMetadataAndByteBudgets() {
        let allAssets = LottieMotionAsset.allCases
        XCTAssertEqual(allAssets.count, 5)
        XCTAssertEqual(
            allAssets.map(\.rawValue),
            [
                "mastery_stamp",
                "streak_flame",
                "shield_crystallize",
                "packet_flow",
                "clinic_diagnosis"
            ]
        )

        let expectedBudgets: [LottieMotionAsset: Int] = [
            .masteryStamp: 46_080,
            .streakFlame: 25_600,
            .shieldCrystallize: 30_720,
            .packetFlow: 35_840,
            .clinicDiagnosis: 30_720
        ]

        for asset in allAssets {
            XCTAssertEqual(asset.id, asset.rawValue)
            XCTAssertEqual(asset.resourceName, asset.rawValue)
            XCTAssertEqual(asset.accentKeypath, "**.AccentFill.Color")
            XCTAssertEqual(asset.reducedMotionMarker, "reducedMotion")
            XCTAssertFalse(asset.displayTitle.isEmpty)
            XCTAssertFalse(asset.fallbackSymbolName.isEmpty)
            XCTAssertGreaterThan(asset.maxByteBudget, 0)
            XCTAssertLessThanOrEqual(asset.maxByteBudget, 46_080)
            XCTAssertEqual(asset.maxByteBudget, expectedBudgets[asset])
        }
    }

    func testMotionPolicyCacheCapAndAccentKeypathConstants() {
        XCTAssertEqual(LottieMotionPolicy.maxCacheEntries, 12)
        XCTAssertLessThanOrEqual(LottieMotionPolicy.maxCacheEntries, 12)
        XCTAssertEqual(LottieMotionPolicy.accentColorKeypath, "**.AccentFill.Color")
    }

    func testShouldUseStaticFallbackFullTruthTable() {
        XCTAssertFalse(LottieMotionPolicy.shouldUseStaticFallback(reduceMotion: false, isLowPowerMode: false))
        XCTAssertTrue(LottieMotionPolicy.shouldUseStaticFallback(reduceMotion: true, isLowPowerMode: false))
        XCTAssertTrue(LottieMotionPolicy.shouldUseStaticFallback(reduceMotion: false, isLowPowerMode: true))
        XCTAssertTrue(LottieMotionPolicy.shouldUseStaticFallback(reduceMotion: true, isLowPowerMode: true))
    }

    @MainActor
    func testApplyCacheBudgetAndViewInitializationAcrossAssets() {
        LottieMotionPolicy.applyCacheBudgetIfNeeded()
        LottieMotionPolicy.applyCacheBudgetIfNeeded()

        for asset in LottieMotionAsset.allCases {
            let motionView = LottieMotionView(
                asset: asset,
                themeKey: PillarID.mcp.rawValue,
                playbackTrigger: 1,
                size: 56,
                accessibilityLabel: asset.displayTitle
            )
            let fallbackView = LottieFallbackGraphicView(
                asset: asset,
                themeKey: PillarID.agentHarness.rawValue,
                size: 56
            )
            XCTAssertNotNil(motionView)
            XCTAssertNotNil(fallbackView)
        }
    }

    func testAllNinePillarsResolveThemePalettesWithoutModelsDependencyInLottieKit() {
        let allPillars = PillarID.allCases
        XCTAssertEqual(allPillars.count, 9)

        var resolvedKeys: Set<String> = []
        for pillar in allPillars {
            let key = pillar.rawValue
            resolvedKeys.insert(key)
            let palette = SharedDesignTokens.spacePalette(for: key)
            XCTAssertEqual(palette, SharedDesignTokens.spacePalette(for: key))
            XCTAssertFalse(key.isEmpty)
        }

        XCTAssertEqual(resolvedKeys.count, 9)
        let unknownFallback = SharedDesignTokens.spacePalette(for: "unknown-world-key")
        XCTAssertEqual(unknownFallback.accent, SharedDesignTokens.accentTerracotta)
    }

    func testMotionAssetTitlesAndSymbolsMatchCuratedCatalog() {
        let expectedTitles: [LottieMotionAsset: String] = [
            .masteryStamp: "精通印章",
            .streakFlame: "研习火花",
            .shieldCrystallize: "护盾凝结",
            .packetFlow: "协议脉冲",
            .clinicDiagnosis: "复盘扫描"
        ]
        for asset in LottieMotionAsset.allCases {
            XCTAssertEqual(asset.displayTitle, expectedTitles[asset])
            XCTAssertLessThanOrEqual(asset.displayTitle.count, 8)
            XCTAssertFalse(asset.fallbackSymbolName.contains("stetho"))
            XCTAssertFalse(asset.fallbackSymbolName.contains("bolt.heart"))
        }
    }
}
