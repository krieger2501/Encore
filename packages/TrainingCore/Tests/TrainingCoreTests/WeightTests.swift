import Testing

@testable import TrainingCore

struct WeightTests {
    @Test(arguments: [("37,5", 37_500), ("37.5", 37_500), ("+15", 15_000), ("-32", -32_000), ("-0", 0), ("11,34", 11_340)])
    func parsesKilograms(text: String, grams: Int) {
        #expect(Weight(parsing: text) == Weight(grams: grams))
    }

    @Test(arguments: ["", "-", "+", "1:30", "abc", "1,2,3", ",5", "5,", "1,2345", "--5"])
    func rejectsEverythingElse(text: String) {
        #expect(Weight(parsing: text) == nil)
    }

    @Test func smallStepsStayExact() {
        let total = (0..<8).reduce(Weight.zero) { sum, _ in sum + .kilograms(1.25) }
        #expect(total == .kilograms(10))
    }
}
