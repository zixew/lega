import Contacts
import Foundation

struct ContactInfo: Identifiable, Equatable {
    let id: String
    let name: String
    let phones: [String]
    let emails: [String]
    let organization: String

    var isEmpty: Bool {
        name.trimmingCharacters(in: .whitespaces).isEmpty && organization.isEmpty && phones.isEmpty && emails.isEmpty
    }
    var weight: Int { phones.count + emails.count + (name.isEmpty ? 0 : 1) }
}

enum ContactMatcher {
    /// Digits only, last nine, so +62 812 and 0812 match.
    static func normalizedPhone(_ raw: String) -> String? {
        let digits = raw.filter(\.isNumber)
        guard digits.count >= 6 else { return nil }
        return String(digits.suffix(9))
    }

    static func keys(for contact: ContactInfo) -> [String] {
        var keys: [String] = []
        let name = contact.name.trimmingCharacters(in: .whitespaces).lowercased()
        if !name.isEmpty { keys.append("n:" + name) }
        keys += contact.phones.compactMap(normalizedPhone).map { "p:" + $0 }
        keys += contact.emails.map { "e:" + $0.lowercased() }
        return keys
    }

    /// Groups contacts that share a name, phone number or email. Empty contacts never group.
    static func duplicateGroups(_ contacts: [ContactInfo]) -> [[ContactInfo]] {
        let usable = contacts.filter { !$0.isEmpty }
        var parent = Array(0..<usable.count)
        func find(_ x: Int) -> Int {
            var x = x
            while parent[x] != x { parent[x] = parent[parent[x]]; x = parent[x] }
            return x
        }
        var owner: [String: Int] = [:]
        for (index, contact) in usable.enumerated() {
            for key in keys(for: contact) {
                if let other = owner[key] {
                    parent[find(index)] = find(other)
                } else {
                    owner[key] = index
                }
            }
        }
        var buckets: [Int: [ContactInfo]] = [:]
        for (index, contact) in usable.enumerated() { buckets[find(index), default: []].append(contact) }
        return buckets.values.filter { $0.count > 1 }.map { $0.sorted { $0.weight > $1.weight } }
    }
}

enum ContactsError: LocalizedError {
    case denied
    var errorDescription: String? { tr("Contacts access is off.") }
}

struct ContactsService {
    private let store = CNContactStore()
    private let keys: [CNKeyDescriptor] = [
        CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
        CNContactOrganizationNameKey as CNKeyDescriptor,
        CNContactPhoneNumbersKey as CNKeyDescriptor,
        CNContactEmailAddressesKey as CNKeyDescriptor,
    ]

    func requestAccess() async -> Bool {
        (try? await store.requestAccess(for: .contacts)) ?? false
    }

    func load() throws -> [ContactInfo] {
        var result: [ContactInfo] = []
        let request = CNContactFetchRequest(keysToFetch: keys)
        try store.enumerateContacts(with: request) { contact, _ in
            result.append(ContactInfo(
                id: contact.identifier,
                name: CNContactFormatter.string(from: contact, style: .fullName) ?? "",
                phones: contact.phoneNumbers.map { $0.value.stringValue },
                emails: contact.emailAddresses.map { $0.value as String },
                organization: contact.organizationName
            ))
        }
        return result
    }

    /// Keeps the first contact, adds any phone numbers and emails it lacks, deletes the rest.
    /// The save is a single request, so a failure leaves every contact in the group untouched.
    func merge(_ group: [ContactInfo]) throws {
        guard let keepInfo = group.first else { return }
        let keep = try store.unifiedContact(withIdentifier: keepInfo.id, keysToFetch: keys).mutableCopy() as! CNMutableContact
        var phones = keep.phoneNumbers
        var emails = keep.emailAddresses
        let request = CNSaveRequest()
        for info in group.dropFirst() {
            let other = try store.unifiedContact(withIdentifier: info.id, keysToFetch: keys)
            for phone in other.phoneNumbers {
                let key = ContactMatcher.normalizedPhone(phone.value.stringValue)
                if !phones.contains(where: { ContactMatcher.normalizedPhone($0.value.stringValue) == key }) { phones.append(phone) }
            }
            for email in other.emailAddresses where !emails.contains(where: { ($0.value as String).lowercased() == (email.value as String).lowercased() }) {
                emails.append(email)
            }
            request.delete(other.mutableCopy() as! CNMutableContact)
        }
        keep.phoneNumbers = phones
        keep.emailAddresses = emails
        request.update(keep)
        try store.execute(request)
    }

    func delete(_ infos: [ContactInfo]) throws {
        let request = CNSaveRequest()
        for info in infos {
            let contact = try store.unifiedContact(withIdentifier: info.id, keysToFetch: keys)
            request.delete(contact.mutableCopy() as! CNMutableContact)
        }
        try store.execute(request)
    }
}
