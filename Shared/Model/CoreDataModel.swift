import CoreData

/// The Core Data model, built in code so the app and the widget extension share one definition.
///
/// CloudKit rules this model follows: every attribute is optional or has a default,
/// there are no unique constraints, and every relationship is optional with an inverse.
/// Once the CloudKit schema is deployed to production, only add new entities or attributes.
enum CoreDataModel {
    static let shared: NSManagedObjectModel = makeModel()

    private static func makeModel() -> NSManagedObjectModel {
        let baby = NSEntityDescription()
        baby.name = "Baby"
        baby.managedObjectClassName = "NNBaby"

        let event = NSEntityDescription()
        event.name = "Event"
        event.managedObjectClassName = "NNEvent"

        baby.properties = [
            attribute("id", .UUIDAttributeType),
            attribute("name", .stringAttributeType),
            attribute("birthDate", .dateAttributeType),
            attribute("createdAt", .dateAttributeType),
        ]

        event.properties = [
            attribute("id", .UUIDAttributeType),
            attribute("kind", .stringAttributeType),
            attribute("startDate", .dateAttributeType),
            attribute("endDate", .dateAttributeType),
            attribute("updatedAt", .dateAttributeType),
            // Breastfeeding
            attribute("leftSeconds", .doubleAttributeType, default: 0.0),
            attribute("rightSeconds", .doubleAttributeType, default: 0.0),
            attribute("activeSide", .stringAttributeType),
            attribute("activeSideSince", .dateAttributeType),
            attribute("lastSide", .stringAttributeType),
            // Bottle
            attribute("volumeML", .doubleAttributeType, default: 0.0),
            attribute("bottleContent", .stringAttributeType),
            // Pump
            attribute("leftML", .doubleAttributeType, default: 0.0),
            attribute("rightML", .doubleAttributeType, default: 0.0),
            // Sleep
            attribute("sleepType", .stringAttributeType),
            // Diaper
            attribute("diaperType", .stringAttributeType),
            // Growth
            attribute("weightKg", .doubleAttributeType, default: 0.0),
            attribute("lengthCm", .doubleAttributeType, default: 0.0),
            attribute("headCm", .doubleAttributeType, default: 0.0),
            // Medicine
            attribute("medicineName", .stringAttributeType),
            attribute("dose", .stringAttributeType),
            // Temperature
            attribute("temperatureC", .doubleAttributeType, default: 0.0),
            // Any kind
            attribute("note", .stringAttributeType),
        ]

        let events = NSRelationshipDescription()
        events.name = "events"
        events.destinationEntity = event
        events.isOptional = true
        events.minCount = 0
        events.maxCount = 0 // to-many
        events.deleteRule = .cascadeDeleteRule

        let eventBaby = NSRelationshipDescription()
        eventBaby.name = "baby"
        eventBaby.destinationEntity = baby
        eventBaby.isOptional = true
        eventBaby.minCount = 0
        eventBaby.maxCount = 1
        eventBaby.deleteRule = .nullifyDeleteRule

        events.inverseRelationship = eventBaby
        eventBaby.inverseRelationship = events

        baby.properties.append(events)
        event.properties.append(eventBaby)

        let model = NSManagedObjectModel()
        model.entities = [baby, event]
        return model
    }

    private static func attribute(_ name: String, _ type: NSAttributeType, default value: Any? = nil) -> NSAttributeDescription {
        let attr = NSAttributeDescription()
        attr.name = name
        attr.attributeType = type
        attr.isOptional = true
        attr.defaultValue = value
        return attr
    }
}
