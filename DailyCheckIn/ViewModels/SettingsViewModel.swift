//
//  SettingsViewModel.swift
//  DailyCheckIn
//
//  Created by Wahid on 11.08.26.
//

import Foundation
import Combine
import UserNotifications

final class SettingsViewModel: ObservableObject {
    
    @Published private(set) var personalReminderEnabled: Bool
    @Published private(set) var professionalReminderEnabled: Bool
    @Published private(set) var displayName: String
    @Published private(set) var personalReminderTime: Date
    @Published private(set) var professionalReminderTime: Date
    @Published private(set) var profileImageData: Data?
    
    @Published private(set) var statusMessage: String = ""
    @Published private(set) var lastManualBackupExportDate: Date?
    @Published private(set) var notificationAuthorizationStatus: UNAuthorizationStatus = .notDetermined
    
    private let notificationService: NotificationService
    private let userDefaults: UserDefaults
    private let calendar = Calendar.current
    private let displayNameKey = "display_name"
    private let lastManualBackupExportTimestampKey =
        "last_manual_backup_export_timestamp"

    
    private var cancellables = Set<AnyCancellable>()
    
    private let personalReminderEnabledKey =
        "personal_reminder_enabled"
    
    private let professionalReminderEnabledKey =
        "professional_reminder_enabled"
    
    private let personalReminderHourKey =
        "personal_reminder_hour"
    
    private let personalReminderMinuteKey =
        "personal_reminder_minute"
    
    private let professionalReminderHourKey =
        "professional_reminder_hour"
    
    private let professionalReminderMinuteKey =
        "professional_reminder_minute"
    
    init(
        notificationService: NotificationService =
            NotificationService(),
        userDefaults: UserDefaults = .standard,
    ) {
        self.notificationService = notificationService
        self.userDefaults = userDefaults
        self.personalReminderEnabled = userDefaults.bool(
            forKey: personalReminderEnabledKey
        )
        
        self.professionalReminderEnabled = userDefaults.bool(
            forKey: professionalReminderEnabledKey
        )
        
        self.personalReminderTime = Self.loadTime(
            from: userDefaults,
            hourKey: personalReminderHourKey,
            minuteKey: personalReminderMinuteKey,
            defaultHour: 20,
            defaultMinute: 0
        )
        
        self.professionalReminderTime = Self.loadTime(
            from: userDefaults,
            hourKey: professionalReminderHourKey,
            minuteKey: professionalReminderMinuteKey,
            defaultHour: 17,
            defaultMinute: 30
        )
        
        self.displayName = userDefaults.string(
            forKey: displayNameKey
        ) ?? "YourName"
        let exportTimestamp = userDefaults.double(
            forKey: lastManualBackupExportTimestampKey
        )

        self.lastManualBackupExportDate =
            exportTimestamp > 0
            ? Date(timeIntervalSince1970: exportTimestamp)
            : nil
        refreshNotificationPermissionStatus()
    }
    
    func refreshNotificationPermissionStatus(){
        notificationService
            .notificationPermissionStatus()
            .receive(on: DispatchQueue.main)
            .sink { [weak self]  status in
                self?.notificationAuthorizationStatus = status
            }
            .store(in: &cancellables)
    }
    
    var notificationsAreDenied: Bool {
        notificationAuthorizationStatus == .denied
    }
    
    func updateDisplayName(
        _ name: String
    ) {
        let trimmedName = name
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            )

        displayName = trimmedName

        if trimmedName.isEmpty {
            userDefaults.removeObject(
                forKey: displayNameKey
            )

            statusMessage = "Name cleared."
            return
        }

        userDefaults.set(
            trimmedName,
            forKey: displayNameKey
        )

        statusMessage = "Name updated."
    }
    
    func updatePersonalReminderEnabled(
        _ isEnabled: Bool
    ) {
        if !isEnabled {
            personalReminderEnabled = false
            
            userDefaults.set(
                false,
                forKey: personalReminderEnabledKey
            )
            
            notificationService.cancelPersonalReminder()
            statusMessage = "Personal reminder disabled."
            return
        }
        
        schedulePersonalReminder()
    }
    
    func updateProfessionalReminderEnabled(
        _ isEnabled: Bool
    ) {
        if !isEnabled {
            professionalReminderEnabled = false
            
            userDefaults.set(
                false,
                forKey: professionalReminderEnabledKey
            )
            
            notificationService.cancelProfessionalReminder()
            statusMessage = "Professional reminder disabled."
            return
        }
        
        scheduleProfessionalReminder()
    }
    
    func updatePersonalReminderTime(
        _ time: Date
    ) {
        personalReminderTime = time
        
        saveTime(
            time,
            hourKey: personalReminderHourKey,
            minuteKey: personalReminderMinuteKey
        )
        
        if personalReminderEnabled {
            schedulePersonalReminder()
        }
    }
    
    func updateProfessionalReminderTime(
        _ time: Date
    ) {
        professionalReminderTime = time
        
        saveTime(
            time,
            hourKey: professionalReminderHourKey,
            minuteKey: professionalReminderMinuteKey
        )
        
        if professionalReminderEnabled {
            scheduleProfessionalReminder()
        }
    }
    
    private func schedulePersonalReminder() {
        let components = calendar.dateComponents(
            [.hour, .minute],
            from: personalReminderTime
        )
        
        guard let hour = components.hour,
              let minute = components.minute else {
            return
        }
        
        notificationService
            .requestAuthorization()
            .flatMap { [notificationService] granted
                -> AnyPublisher<Void, Error> in
                
                guard granted else {
                    return Fail(
                        error: SettingsError
                            .notificationPermissionDenied
                    )
                    .eraseToAnyPublisher()
                }
                
                return notificationService
                    .schedulePersonalReminder(
                        hour: hour,
                        minute: minute
                    )
            }
            .sink(
                receiveCompletion: { [weak self] completion in
                    if case .failure = completion {
                        self?.personalReminderEnabled = false
                        self?.userDefaults.set(
                            false,
                            forKey: self!.personalReminderEnabledKey
                        )
                        self?.notificationAuthorizationStatus = .denied
                        self?.statusMessage =
                            "Notifications are disabled. Open iPhone Settings."
                    }
                },
                receiveValue: { [weak self] in
                    guard let self else {
                        return
                    }
                    
                    self.personalReminderEnabled = true
                    
                    self.userDefaults.set(
                        true,
                        forKey: self.personalReminderEnabledKey
                    )
                    
                    self.statusMessage =
                        "Personal reminder scheduled."
                }
            )
            .store(in: &cancellables)
    }
    
    private func scheduleProfessionalReminder() {
        let components = calendar.dateComponents(
            [.hour, .minute],
            from: professionalReminderTime
        )
        
        guard let hour = components.hour,
              let minute = components.minute else {
            return
        }
        
        notificationService
            .requestAuthorization()
            .flatMap { [notificationService] granted
                -> AnyPublisher<Void, Error> in
                
                guard granted else {
                    return Fail(
                        error: SettingsError
                            .notificationPermissionDenied
                    )
                    .eraseToAnyPublisher()
                }
                
                return notificationService
                    .scheduleProfessionalReminder(
                        hour: hour,
                        minute: minute
                    )
            }
            .sink(
                receiveCompletion: { [weak self] completion in
                    if case .failure = completion {
                        self?.professionalReminderEnabled = false
                        self?.userDefaults.set(
                            false,
                            forKey: self!.professionalReminderEnabledKey
                        )
                        self?.notificationAuthorizationStatus = .denied
                        self?.statusMessage =
                            "Notifications are disabled. Open iPhone Settings."
                    }
                },
                receiveValue: { [weak self] in
                    guard let self else {
                        return
                    }
                    
                    self.professionalReminderEnabled = true
                    
                    self.userDefaults.set(
                        true,
                        forKey: self.professionalReminderEnabledKey
                    )
                    
                    self.statusMessage =
                        "Professional reminder scheduled."
                }
            )
            .store(in: &cancellables)
    }
    
    private func saveTime(
        _ date: Date,
        hourKey: String,
        minuteKey: String
    ) {
        let components = calendar.dateComponents(
            [.hour, .minute],
            from: date
        )
        
        userDefaults.set(
            components.hour ?? 0,
            forKey: hourKey
        )
        
        userDefaults.set(
            components.minute ?? 0,
            forKey: minuteKey
        )
    }
    
    private static func loadTime(
        from userDefaults: UserDefaults,
        hourKey: String,
        minuteKey: String,
        defaultHour: Int,
        defaultMinute: Int
    ) -> Date {
        let hour = userDefaults.object(
            forKey: hourKey
        ) as? Int ?? defaultHour
        
        let minute = userDefaults.object(
            forKey: minuteKey
        ) as? Int ?? defaultMinute
        
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        
        return Calendar.current.date(
            from: components
        ) ?? Date()
    }
    
    func markManualBackupExportCompleted(
        on date: Date = Date()
    ) {
        lastManualBackupExportDate = date

        userDefaults.set(
            date.timeIntervalSince1970,
            forKey: lastManualBackupExportTimestampKey
        )

        statusMessage = "Backup export completed."
    }

    func needsManualBackupExportReminder(
        on date: Date = Date()
    ) -> Bool {
        guard let lastManualBackupExportDate else {
            return true
        }

        let sevenDays: TimeInterval =
            7 * 24 * 60 * 60

        return date.timeIntervalSince(
            lastManualBackupExportDate
        ) >= sevenDays
    }
    
    func setStatusMessage(
        _ message: String
    ) {
        statusMessage = message
    }
}

enum SettingsError: Error {
    case notificationPermissionDenied
    case notificationPermissionNotDetermined
}

