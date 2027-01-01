import Foundation

enum Links {
    static let terms = URL(string: "https://weelee.co.za/terms-of-use/")!
    static let privacy = URL(string: "https://weelee.co.za/weelee-privacy-policy/")!
    static let buying = URL(string: "https://weelee.co.za/weelee-terms-and-conditions-buying-a-car/")!
    static let selling = URL(string: "https://weelee.co.za/weelee-terms-and-conditions-selling-a-car-and-general/")!
    static let returns = URL(string: "https://weelee.co.za/returns-policy/")!
    static let complaints = URL(string: "https://weelee.co.za/complaints-process-policy/")!
    static let paia = URL(string: "https://weelee.co.za/weelee-paia/")!
    static let dataRequest = URL(string: "https://weelee.co.za/data-subject-request/")!
    static let sellSite = URL(string: "https://sellmycar.weelee.co.za/")!

    static let legalPages: [(String, URL)] = [
        ("Terms of Use", terms), ("Privacy Policy", privacy), ("Terms: buying a car", buying), ("Terms: selling a car", selling),
        ("Returns Policy", returns), ("Complaints Process", complaints), ("PAIA Manual", paia), ("Request my data", dataRequest),
    ]

    static let phone = "0861 933 533"
    static let tel = URL(string: "tel:0861933533")!
    static let email = "info@weelee.co.za"
    static func mail(subject: String? = nil) -> URL {
        let s = subject.flatMap { $0.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) }
        return URL(string: "mailto:\(email)\(s.map { "?subject=\($0)" } ?? "")")!
    }

    struct Social: Identifiable { let name: String; let image: String; let url: URL; var id: String { name } }
    static let socials: [Social] = [
        Social(name: "Facebook", image: "social-facebook", url: URL(string: "https://www.facebook.com/Weelee.co.za")!),
        Social(name: "Instagram", image: "social-instagram", url: URL(string: "https://www.instagram.com/weelee.co.za/")!),
        Social(name: "TikTok", image: "social-tiktok", url: URL(string: "https://www.tiktok.com/@weelee.co.za")!),
        Social(name: "YouTube", image: "social-youtube", url: URL(string: "https://www.youtube.com/@weelee_sa")!),
    ]

    static func directions(_ address: String) -> URL {
        let q = address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? address
        return URL(string: "https://maps.apple.com/?q=\(q)")!
    }
}
