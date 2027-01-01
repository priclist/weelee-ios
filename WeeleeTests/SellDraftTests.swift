import Foundation
import Testing
@testable import Weelee

@Suite struct SellDraftTests {
    @Test func southAfricanCellphoneNumbers() {
        #expect(SellDraft.localPhone("082 123 4567") == "0821234567")
        #expect(SellDraft.localPhone("+27 82 123 4567") == "0821234567")
        #expect(SellDraft.localPhone("0027821234567") == "0821234567")
        #expect(SellDraft.localPhone("012 345 6789") == nil) // a landline
        #expect(SellDraft.localPhone("082 123") == nil)
    }

    @Test func eachStepSaysWhatIsMissing() {
        var draft = SellDraft()
        #expect(draft.missing(on: 0) != nil)
        draft.category = .car
        #expect(draft.missing(on: 0) == nil)
        draft.year = "1940"
        #expect(draft.missing(on: 1, thisYear: 2027) == "Enter the year, like 2022.")
        draft.year = "2022"; draft.make = "Toyota"; draft.model = "Corolla"
        #expect(draft.missing(on: 1, thisYear: 2027) == nil)
        draft.mileage = "3 000 000"
        #expect(draft.missing(on: 2) == "Check the mileage. It looks too high.")
    }

    @Test func settlementIsOnlySentWhenFinanced() {
        var draft = SellDraft()
        draft.settlement = "R50 000"
        draft.financed = false
        #expect(draft.request.settlement == nil)
        draft.financed = true
        #expect(draft.request.settlement == 50_000)
    }

    @Test func theWeeleeFormOnlyTrustsWeeleePages() {
        let url = { (text: String) in URL(string: text)! }
        #expect(WeeleeFormScript.isWeelee(url("https://sellmycar.weelee.co.za/form")))
        #expect(!WeeleeFormScript.isWeelee(url("https://weelee.co.za.example.com/")))
        #expect(!WeeleeFormScript.isWeelee(url("http://sellmycar.weelee.co.za/")))
        #expect(WeeleeFormScript.isThankYou(url("https://sellmycar.weelee.co.za/SellThankYou?id=1")))
        #expect(WeeleeFormScript.parse(#"{"type":"done"}"#) == .done)
        #expect(WeeleeFormScript.parse(#"{"type":"ask","what":"model"}"#) == .ask("model"))
        #expect(WeeleeFormScript.parse("not json") == nil)
    }
}
