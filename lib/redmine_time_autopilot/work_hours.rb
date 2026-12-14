# frozen_string_literal: true

module RedmineTimeAutopilot
  # Anschluss an das Plugin Work Hours (redmine_work_hours), wenn es
  # installiert ist: Dort liegen die Arbeitszeit je Wochentag und der Block
  # „Wochenstunden“ (bis 0.2 in diesem Plugin). Ohne Work Hours gibt es auf
  # der Seite „Zeiten“ kein Tagesziel; gebucht wird wie gewohnt.
  module WorkHours
    module_function

    def installed?
      Redmine::Plugin.installed?(:redmine_work_hours)
    end

    # Stunden je Wochentag (1 = Montag … 7 = Sonntag) oder nil
    def schedule(user)
      installed? ? RedmineWorkHours::Schedule.new(user).hours : nil
    end
  end
end
