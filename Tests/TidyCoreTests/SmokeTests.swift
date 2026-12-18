import Testing

@testable import TidyCore

@Test func riskCasesExist() { #expect(Risk.allCases.count == 3) }
