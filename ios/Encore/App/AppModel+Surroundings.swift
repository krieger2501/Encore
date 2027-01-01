import Foundation
import TrainingCore
import TrainingStore

// What comes from outside of the app: Apple Health and the location. All of it is optional.
extension AppModel {
    // MARK: - Apple Health

    /// Turns the connection on after iOS has asked. Says why if that is not possible.
    func connectHealth() async {
        do {
            try await Health.requestAccess(cardio: settings.showsCardio, bodyWeight: settings.showsBody, waist: settings.showsWaist, food: settings.showsEnergy)
            settings.usesHealth = true
            await readWeights()
            await readEaten()
        } catch {
            settings.usesHealth = false
            failure = localized("Apple Health is not available for this version of the app. Everything else keeps working.")
        }
    }

    func finished(_ workout: Workout) {
        guard settings.usesHealth else { return }
        let end = Date.now
        Task { await Health.save(workout, end: end) }
    }

    func saved(_ entry: CardioEntry) {
        if cardioPlan != nil { cardioPlan = nil }
        guard settings.usesHealth else { return }
        Task {
            await Health.save(entry)
            await readPulse()
        }
    }

    func saved(_ weight: BodyWeight) {
        guard settings.usesHealth else { return }
        Task { await Health.save(weight) }
    }

    func saved(_ waist: Waist) {
        guard settings.usesHealth else { return }
        Task { await Health.save(waist) }
    }

    func deleted(_ id: UUID, isWeight: Bool = false) {
        guard settings.usesHealth else { return }
        Task { await Health.delete(id, isWeight: isWeight) }
    }

    /// Watch and AirPods deliver late, so entries of the last week are asked for again until there is a pulse.
    func readPulse() async {
        guard settings.usesHealth, settings.showsCardio else { return }
        let weekAgo = Date.now.addingTimeInterval(-7 * 86_400)
        for entry in read({ try $0.cardio(since: weekAgo) }) ?? [] where entry.pulse == nil {
            guard let pulse = await Health.averagePulse(during: entry) else { continue }
            var known = entry
            known.pulse = pulse
            save { try $0.save(known) }
        }
    }

    /// Takes over new values from the scale. Days that already have a value in Encore stay as they are.
    func readWeights() async {
        guard settings.usesHealth, settings.showsBody else { return }
        let start = weightsReadUntil ?? Date.now.addingTimeInterval(-90 * 86_400)
        let found = await Health.weights(since: start)
        guard let newest = found.last else { return }
        let known = Set((read { try $0.bodyWeights(since: start.addingTimeInterval(-86_400)) } ?? []).map {
            Calendar.current.startOfDay(for: $0.measuredAt)
        })
        let new = found.filter { !known.contains(Calendar.current.startOfDay(for: $0.measuredAt)) }
        if !new.isEmpty {
            guard save({ store in for weight in new { try store.save(weight) } }) else { return }
        }
        weightsReadUntil = newest.measuredAt.addingTimeInterval(1)
    }

    // MARK: - Location

    /// With one gym there is nothing to recognise, and whoever said no to iOS is not asked again.
    var canOfferDetection: Bool { !settings.detectsGym && !settings.wasOfferedDetection && !Location.isDenied }

    /// Asks for permission right at the switch, not later when a workout starts.
    func detectGyms(_ isOn: Bool) async {
        settings.detectsGym = isOn
        guard isOn else {
            detectedGymID = nil
            save { try $0.forgetPlaces() }
            return
        }
        _ = await Location.current()
        if Location.isDenied {
            settings.detectsGym = false
            failure = localized("Encore may not use your location. You can allow it in the settings of iOS.")
        } else {
            await detectGym()
        }
    }

    /// Chooses the gym the user is in. Never during a workout, and with one gym nobody has to know where it is.
    func detectGym() async {
        guard settings.detectsGym, setup.gyms.count > 1, setup.activeWorkout == nil, read({ try $0.places() })?.isEmpty == false,
            let here = await Location.current(), setup.activeWorkout == nil
        else { return }
        detectedGymID = read { try $0.gym(nearLatitude: here.latitude, longitude: here.longitude) } ?? nil
        if let detectedGymID { currentGymID = detectedGymID }
    }

    /// Whoever starts a workout is in the gym. That is the moment to learn where it is.
    func learnPlace(of gym: Gym) {
        guard settings.detectsGym, setup.gyms.count > 1,
            read({ try $0.places() })?.contains(where: { $0.gymID == gym.id }) == false
        else { return }
        Task { await setPlace(of: gym) }
    }

    @discardableResult
    func setPlace(of gym: Gym) async -> Bool {
        guard let here = await Location.current() else { return false }
        return save { try $0.save(GymPlace(gymID: gym.id, latitude: here.latitude, longitude: here.longitude)) }
    }
}
