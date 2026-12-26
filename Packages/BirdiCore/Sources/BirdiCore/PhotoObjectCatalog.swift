import Foundation

/// One thing Photo Hunt may ask for.
public struct PhotoObject: Identifiable, Hashable, Sendable {
    /// Stored in `HeavySleeperConfig.photoTargetObjects`.
    public let id: String
    public let name: String
    /// The name with its article, for sentences such as "Find a mug or cup".
    public let sentenceName: String
    /// Identifiers of Vision's classifier that count as this object.
    public let labels: [String]
    public let isDefault: Bool
}

/// The objects Photo Hunt may ask for (D-10). Every label is one the classifier really has, and nothing on the
/// list can be reached from bed.
public enum PhotoObjectCatalog {
    public static let all: [PhotoObject] = [
        PhotoObject(
            id: "mug", name: "Mug or cup", sentenceName: "a mug or cup",
            labels: ["mug", "cup"], isDefault: true),
        PhotoObject(
            id: "shoe", name: "Shoe", sentenceName: "a shoe",
            labels: ["shoes", "sneaker", "footwear", "sandal"], isDefault: true),
        PhotoObject(
            id: "chair", name: "Chair", sentenceName: "a chair",
            labels: ["chair", "chair_other", "folding_chair", "swivel_chair", "armchair"], isDefault: true),
        PhotoObject(
            id: "sink", name: "Sink or faucet", sentenceName: "a sink or faucet",
            labels: ["kitchen_sink", "kitchen_faucet", "bathroom_faucet"], isDefault: true),
        PhotoObject(
            id: "refrigerator", name: "Refrigerator", sentenceName: "a refrigerator",
            labels: ["refrigerator"], isDefault: true),
        PhotoObject(
            id: "microwave", name: "Microwave", sentenceName: "a microwave",
            labels: ["microwave"], isDefault: false),
        PhotoObject(
            id: "toaster", name: "Toaster", sentenceName: "a toaster",
            labels: ["toaster", "toaster_oven"], isDefault: false),
        PhotoObject(
            id: "kettle", name: "Kettle or teapot", sentenceName: "a kettle or teapot",
            labels: ["kettle", "teapot"], isDefault: false),
        PhotoObject(
            id: "stove", name: "Stove or oven", sentenceName: "a stove or oven",
            labels: ["stove", "oven", "kitchen_oven"], isDefault: false),
        PhotoObject(
            id: "toilet", name: "Toilet", sentenceName: "a toilet",
            labels: ["toilet_seat"], isDefault: false),
        PhotoObject(
            id: "washer", name: "Washing machine", sentenceName: "a washing machine",
            labels: ["laundry_machine"], isDefault: false),
        PhotoObject(
            id: "trash_can", name: "Trash can", sentenceName: "a trash can",
            labels: ["trash_can"], isDefault: false),
        PhotoObject(
            id: "television", name: "TV", sentenceName: "a TV",
            labels: ["television"], isDefault: false),
        PhotoObject(
            id: "plant", name: "Plant", sentenceName: "a plant",
            labels: ["plant", "decorative_plant"], isDefault: false),
        PhotoObject(
            id: "backpack", name: "Backpack", sentenceName: "a backpack",
            labels: ["backpack"], isDefault: false),
        PhotoObject(
            id: "umbrella", name: "Umbrella", sentenceName: "an umbrella",
            labels: ["umbrella"], isDefault: false),
    ]

    /// Names that older builds stored and that are not ids now. There is no toothbrush in the classifier.
    private static let renamed = ["coffee mug": "mug", "toothbrush": "refrigerator"]

    public static var defaultIDs: [String] {
        all.filter(\.isDefault).map(\.id)
    }

    public static func object(id: String) -> PhotoObject? {
        all.first { $0.id == id }
    }

    /// A stored list as catalog ids: old names mapped, unknown ones dropped, in catalog order without duplicates.
    /// A list with nothing left becomes the defaults.
    public static func migrated(_ stored: [String]) -> [String] {
        let ids = Set(stored.map { renamed[$0] ?? $0 })
        let known = all.map(\.id).filter(ids.contains)
        return known.isEmpty ? defaultIDs : known
    }

    /// The object for one occurrence (D-08). An empty or unknown list picks from the defaults.
    public static func pick<G: RandomNumberGenerator>(from ids: [String], using generator: inout G) -> PhotoObject {
        let choices = migrated(ids).compactMap(object(id:))
        // `migrated` never returns an empty list and every id in it is in the catalog.
        return choices.randomElement(using: &generator) ?? all[0]
    }

    /// True when one of the photo's labels is one of the object's, compared exactly and case-sensitively.
    public static func matches(_ labels: [String], object: PhotoObject) -> Bool {
        labels.contains { object.labels.contains($0) }
    }
}
