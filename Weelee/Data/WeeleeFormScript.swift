import Foundation

/// Fills in Weelee's own sell page (sellmycar.weelee.co.za) with the customer's answers.
/// It never submits: the customer checks each step and taps Submit themselves.
enum WeeleeFormScript {
    enum Message: Equatable { case ask(String), photos, done, stuck }

    static func parse(_ body: Any) -> Message? {
        guard let text = body as? String, let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let type = json["type"] as? String else { return nil }
        switch type {
        case "ask": return .ask(json["what"] as? String ?? "answer")
        case "photos": return .photos
        case "done": return .done
        default: return .stuck
        }
    }

    /// True once Weelee has accepted the form and moved to its thank-you page.
    static func isThankYou(_ url: URL) -> Bool {
        url.absoluteString.range(of: #"^https://[a-z]+\.weelee\.co\.za/SellThankYou\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    static func isWeelee(_ url: URL) -> Bool {
        url.absoluteString.range(of: #"^https://([a-z0-9-]+\.)*weelee\.co\.za(/|$)"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// The answers in the shape Weelee's form uses, where 1 is yes and 2 is no.
    static func answers(_ d: SellDraft) -> [String: Any] {
        let parts = d.name.trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
        let settlement = Format.number(d.settlement)
        // Their form only takes a settlement amount in this range.
        let knowsSettlement = settlement.map { $0 >= 1000 && $0 <= 10_000_000 } ?? false
        func yes(_ answer: Bool?) -> String { answer == true ? "1" : "2" }
        let categories: [SellCategory: String] = [.car: "VehicleSelection", .bike: "BikeSelection", .truck: "TruckSelection"]
        let available = ["Now": "1", "This week": "2", "This month": "3", "Next month": "4"]
        return [
            "category": categories[d.category ?? .car] ?? "VehicleSelection",
            "make": d.make.trimmed, "year": d.year.trimmed, "model": d.model.trimmed, "variant": d.variant.trimmed,
            "fuel": d.fuel ?? "", "transmission": d.gearbox ?? "", "condition": d.condition ?? "",
            "km": Format.number(d.mileage) ?? 0, "damage": d.damage.trimmed, "ownedFor": d.ownedFor ?? "",
            "history": SellDraft.histories.first { $0.label == d.serviceHistory }?.pattern ?? "",
            "plate": d.plate.trimmed.uppercased(), "warranty": yes(d.warranty), "financed": yes(d.financed),
            "settlement": d.financed == true && knowsSettlement ? (settlement as Any) : NSNull(),
            "papers": yes(d.hasPapers),
            "firstName": parts.first ?? "", "surname": parts.dropFirst().joined(separator: " "), "email": d.email.trimmed,
            "phone": SellDraft.localPhone(d.phone) ?? "", "whatsapp": SellDraft.localPhone(d.whatsapp) ?? "",
            "suburb": d.location.trimmed, "price": Format.number(d.price).map { $0 as Any } ?? NSNull(),
            "available": available[d.when ?? ""] ?? "", "photos": d.photos.count,
        ]
    }

    /// Text that is safe to place inside a script.
    private static func literal(_ value: Any) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed])) ?? Data("null".utf8)
        return (String(data: data, encoding: .utf8) ?? "null")
            .replacingOccurrences(of: "<", with: "\\u003c")
            .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
            .replacingOccurrences(of: "\u{2029}", with: "\\u2029")
    }

    /// Lets the page talk back to the app the same way it did in the React Native version.
    static let bridge = """
    window.ReactNativeWebView = { postMessage: function (m) { window.webkit.messageHandlers.weelee.postMessage(m); } };
    """

    static func fill(_ d: SellDraft) -> String {
        template.replacingOccurrences(of: "__ANSWERS__", with: literal(answers(d)))
    }

    /// Passes one photo to Weelee's page. When the last one arrives they are all added, as if picked there.
    static func photo(name: String, base64: String, total: Int) -> String {
        """
        (function () {
          if (location.hostname !== 'sellmycar.weelee.co.za') return;
          var bytes = Uint8Array.from(atob(\(literal(base64))), function (c) { return c.charCodeAt(0); });
          var photos = window.__weeleePhotos = window.__weeleePhotos || [];
          photos.push(new File([bytes], \(literal(name)), { type: 'image/jpeg' }));
          if (photos.length !== \(total)) return;
          var files = new DataTransfer();
          photos.forEach(function (photo) { files.items.add(photo); });
          var input = document.querySelector('#file-uploader1 input[type=file]');
          input.files = files.files;
          input.dispatchEvent(new Event('change', { bubbles: true }));
        })();
        true;
        """
    }

    private static let template = #"""
    (function () {
      if (location.hostname !== 'sellmycar.weelee.co.za' || window.__weeleeFill) return;
      window.__weeleeFill = true;
      var a = __ANSWERS__;
      var post = function (m) { window.ReactNativeWebView.postMessage(JSON.stringify(m)); };
      var wait = function (ms) { return new Promise(function (r) { setTimeout(r, ms); }); };
      var until = async function (test, ms) {
        for (var end = Date.now() + ms; Date.now() < end; await wait(150)) { try { var v = test(); if (v) return v; } catch (e) {} }
        return null;
      };
      var widget = function (id, kind) { return $('#' + id)[kind]('instance'); };
      var plain = function (s) { return String(s).toLowerCase().replace(/[^a-z0-9]/g, ''); };
      var named = function (text) {
        return function (items) {
          var want = plain(text);
          if (!want) return null;
          var same = items.filter(function (i) { return plain(i.value) === want; });
          if (same.length) return same[0];
          var close = items.filter(function (i) { return plain(i.value).indexOf(want) >= 0; });
          return close.length === 1 ? close[0] : null;
        };
      };
      var ask = async function (what, id, filled) {
        if (filled()) return;
        post({ type: 'ask', what: what });
        var el = document.getElementById(id);
        if (el) el.scrollIntoView({ block: 'center' });
        await until(filled, 30 * 60000);
      };
      var choose = async function (id, field, what, match) {
        var filled = function () { return formObj[field] !== '' && formObj[field] != null; };
        var box = await until(function () { var b = widget(id, 'dxSelectBox'); return !b.option('disabled') && b.getDataSource() && b; }, 15000);
        var items = box && await Promise.race([box.getDataSource().load(), wait(15000)]);
        if (filled()) return;
        var found = items && match(items);
        if (found) box.option('value', found.id);
        if (!(await until(filled, found ? 5000 : 1))) await ask(what, id, filled);
      };
      var tap = async function (name, value) {
        var input = value && await until(function () {
          var i = $('input[name=' + name + ']').filter(function () { return this.value === value; }).first();
          return i.length && !i.parent().hasClass('disabled') && i;
        }, 10000);
        try { if (input) input.trigger('click'); } catch (e) {}
        return !!input;
      };
      var type = function (id, kind, value) { try { if (value !== '' && value !== null) widget(id, kind).option('value', value); } catch (e) {} };

      (async function () {
        var ready = await until(function () { return formObj && widget('step3next', 'dxButton') && widget('makes', 'dxSelectBox'); }, 25000);
        if (!ready) throw new Error('form not found');
        document.getElementById(a.category).click();
        if (!(await until(function () { return formObj.type; }, 5000))) throw new Error('category');
        await wait(300);
        await choose('makes', 'make', 'make', named(a.make));
        await choose('years', 'year', 'year', function (items) { return items.find(function (i) { return String(i.value) === a.year; }); });
        await choose('models', 'model', 'model', named(a.model));

        type('firstname', 'dxTextBox', a.firstName);
        type('surname', 'dxTextBox', a.surname);
        type('email', 'dxTextBox', a.email);
        type('cellphone', 'dxTextBox', a.phone);
        type('altnumber', 'dxTextBox', a.whatsapp);
        type('suburb', 'dxAutocomplete', a.suburb);
        type('expprice', 'dxNumberBox', a.price);
        await tap('available', a.available);
        await tap('photos', a.photos ? 'now' : 'later');

        type('damage', 'dxTextArea', a.damage);
        await tap('condition', a.condition);
        await tap('registration', a.plate ? '1' : '2');
        if (a.plate) type('registrationNumber', 'dxTextBox', a.plate);
        await tap('warranty', a.warranty);
        await tap('financed', a.financed);
        if (a.financed === '1') {
          await tap('financedAmount', a.settlement === null ? '2' : '1');
          if (a.settlement !== null) type('outstandingamt', 'dxNumberBox', a.settlement);
        } else {
          await tap('owner', a.papers);
        }
        var history = a.history && await until(function () {
          return $('#servicehistorys input').filter(function () { return new RegExp(a.history).test($(this).parent().text().trim()); })[0];
        }, 10000);
        if (history) $(history).trigger('click');
        await choose('odometer', 'odometer', 'mileage', function (items) {
          return items.find(function (i) { return Number(i.id) >= a.km; }) || items[items.length - 1];
        });
        await choose('ownedfor', 'ownedfor', 'time you have owned it', named(a.ownedFor));
        if (a.photos) post({ type: 'photos' });

        if (!(await tap('fuel', a.fuel))) await ask('fuel type', 'fuel', function () { return formObj.fuel; });
        if (!(await until(function () { return formObj.transmission; }, 1500)) && !(await tap('transmission', a.transmission))) {
          await ask('gearbox', 'transmission', function () { return formObj.transmission; });
        }
        await wait(300);
        await choose('variants', 'variant', 'variant', named(a.variant));
        post({ type: 'done' });
      })().catch(function () { post({ type: 'stuck' }); });
    })();
    true;
    """#
}
