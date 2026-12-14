# frozen_string_literal: true

# Time Autopilot – Zeiterfassung aus erfasster Arbeit für Redmine
#
# Ein Absender (z. B. ein lokales Skript, das Claude-Code-Sitzungen auswertet)
# lädt Arbeitsabschnitte als Entwürfe hoch: Tag, Stunden, Ordner, Branch,
# geänderte Dateien, Ticketnummern, kurze Zusammenfassung. Jede Person legt
# fest, wohin die Arbeit eines Ordners gebucht wird – auf ein Ticket, auf das
# Ticket des Monats oder gar nicht, mit Ausnahmen nach Dateien, Branch oder
# Begriff. Auf der Seite „Zeiten“ beantwortet sie offene Fragen und bucht die
# Woche als normale Zeitbuchungen. Dazu das Widget „Zeit buchen“.
#
# Daten liegen in eigenen Tabellen (time_autopilot_*); gebucht wird mit
# Redmines Rechten (Aufwand buchen, Tickets anlegen).

Redmine::Plugin.register :redmine_time_autopilot do
  name 'Time Autopilot'
  author 'stbt.de'
  author_url 'https://stbt.de/'
  description 'Time tracking for Redmine: proposals from recorded work (e.g. AI agents) with rules per folder, file, branch or word, monthly issues and a quick time entry widget.'
  version '0.3.0'
  url 'https://github.com/stbt-de/redmine-time-autopilot'
  requires_redmine version_or_higher: '6.0.0'

  # Standard-Vorlage für den Betreff des Tickets des Monats; jede Zuordnung
  # kann sie überschreiben
  settings default: { 'subject_template' => '{project} - {year} - {month}' }, partial: 'settings/time_autopilot'

  menu :top_menu, :time_autopilot, { controller: 'time_autopilot', action: 'show' },
       caption: :label_time_autopilot, after: :my_page,
       if: proc { User.current.logged? && User.current.allowed_to_globally?(:log_time) }
end

# Widget auf „Meine Seite“ (bis 1.3 in Dashboard Blocks, Name unverändert,
# damit vorhandene Anordnungen und Einstellungen bleiben):
#   quick_time_entry   Zeit buchen: Ticket suchen, Dauer, buchen
# Der Block „Wochenstunden“ und die Arbeitszeit je Wochentag liegen seit 0.3
# im Plugin Work Hours; ist es installiert, kommt von dort das Tagesziel der
# Seite „Zeiten“, und unter den Wochenstunden steht, was als Vorschlag wartet.
RedmineTimeAutopilot::Hooks
MyController.helper(TimeAutopilotHelper)

# Werkzeuge für den MCP-Server von redmine_mcp_plugin (nur wenn installiert)
require File.expand_path('mcp/registration', __dir__)
TimeAutopilotMcp::Registration.install
