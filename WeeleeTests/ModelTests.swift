import Foundation
import Testing
@testable import Weelee

/// Server replies decode the way weeleeapi sends them (shapes from the Expo app's src/data/types.ts).
@Suite struct ModelTests {
    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(T.self, from: Data(json.utf8))
    }

    private let card = """
    {"id":81975,"stockNumber":"SI-033030","make":"Hyundai","name":"Hyundai Venue","variant":"VENUE 1.2 MOTION","year":null,
     "price":184500,"monthly":null,"mileageKm":50000,"fuel":"Petrol","gearbox":"Manual","body":"SUV","colour":null,
     "branch":null,"photoCount":0,"photo":null}
    """

    @Test func aCarPageWithNullsDecodes() throws {
        let json = """
        {"car":{"id":1,"stockNumber":"S","make":"Audi","name":"Audi A1","variant":"A1","year":2018,"price":215500,"monthly":3906,
          "mileageKm":72000,"fuel":"Petrol","gearbox":"Automatic","body":"Hatchback","colour":"White","branch":"Centurion",
          "photoCount":2,"photo":"/api/photos/1/0?v=a","seats":null,"description":null,"lowMileageShare":80,
          "photos":["/api/photos/1/0?v=a","/api/photos/1/1?v=a"],"specs":[{"title":"Engine","items":[{"label":"Fuel","value":"Petrol"}]}]},
         "similar":[\(card)]}
        """
        let page = try decode(CarPage.self, json)
        #expect(page.car.photos.count == 2)
        #expect(page.car.card.name == "Audi A1")
        #expect(page.similar.first?.year == nil)
        #expect(page.similar.first?.facts.contains("km") == true)
    }

    @Test func activityCountsWhatIsWaiting() throws {
        let details = """
        {"category":"Car","year":2019,"make":"VW","model":"Polo","variant":"","mileageKm":80000,"colour":"Red","fuel":"Petrol",
         "gearbox":"Manual","condition":"Good","hasPapers":true,"warranty":false,"isOwner":true,"financed":false,"settlement":null,
         "name":"Sam Dube","email":"sam@example.com","location":"Centurion","when":"Now","alsoBuying":false}
        """
        let json = """
        {"enquiries":[
           {"id":1,"kind":"question","topic":"Price","contactBy":"Email","viewingAt":null,"createdAt":"2026-12-31T10:00:00Z","car":\(card),"lastSender":"weelee"},
           {"id":2,"kind":"callback","topic":"Call me","contactBy":"Call","viewingAt":null,"createdAt":"2026-12-31T10:00:00Z","car":null,"lastSender":"customer"}],
         "sells":[
           {"id":7,"details":\(details),"status":"contacted","createdAt":"2026-12-31T10:00:00Z","photos":["front"],
            "offers":[{"id":3,"amount":150000,"buyer":"Weelee","validUntil":"2027-01-05T10:00:00Z","accepted":false,"expired":false}]},
           {"id":8,"details":\(details),"status":"paid","createdAt":"2026-12-31T10:00:00Z","photos":[],"offers":[]}]}
        """
        let activity = try decode(Activity.self, json)
        #expect(activity.waiting == 2) // one reply from Weelee, one open offer
        #expect(activity.enquiries[0].messages == nil)
        #expect(activity.sells[0].deciding)
        #expect(!activity.sells[1].deciding)
        #expect(SellStatus.paid.order > SellStatus.sent.order)
    }

    @Test func userNames() throws {
        let user = try decode(User.self, """
        {"phone":"0820000000","firstName":"Thandi","lastName":"Mokoena","email":"t@example.com","area":"Pretoria",
         "contactBy":"WhatsApp","marketing":false,"createdAt":"2026-12-31T10:00:00Z"}
        """)
        #expect(user.initials == "TM")
        #expect(user.fullName == "Thandi Mokoena")
    }

    @Test func aBadDateNeverCrashesAScreen() {
        #expect(abs("not a date".apiDate.timeIntervalSinceNow) < 5)
    }

    @Test func onlyDebugBuildsShowADemoLoginCode() throws {
        let start = try decode(API.LoginStart.self, #"{"email":"a@b.co","demoCode":"123456"}"#)
        #if DEBUG
        #expect(start.shownCode == "123456")
        #else
        #expect(start.shownCode == nil)
        #endif
        let empty = try decode(API.LoginStart.self, #"{"email":"a@b.co","demoCode":""}"#)
        #expect(empty.shownCode == nil)
    }
}
