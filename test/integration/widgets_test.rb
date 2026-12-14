# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# Widget „Zeit buchen“ auf Meine Seite; Anschluss an das Plugin Work Hours
class WidgetsTest < Redmine::IntegrationTest
  include RedmineTimeAutopilot::TestHelper

  fixtures(*FIXTURES, :groups_users)

  def setup
    @user = User.find(2) # jsmith
    log_user('jsmith', 'jsmith')
  end

  def test_widgets_stehen_zur_auswahl
    get '/my/page'
    assert_select 'select#block-select option[value=quick_time_entry]'
  end

  # Vorhandene Anordnung aus Dashboard Blocks: gleiche Blocknamen, kein Umbau nötig
  def test_vorhandene_bloecke_bleiben
    my_page_blocks(@user, :quick_time_entry)
    get '/my/page'
    assert_select '#block-quick_time_entry .ta-quick-time'
    assert_select 'link[href*="time_autopilot_blocks"]'
  end

  # rails-ujs sperrt Knöpfe mit data-disable-with beim Absenden; das Skript des
  # Blocks bucht selbst, der Knopf bliebe nach „kein Ticket gewählt“ gesperrt
  def test_buchen_knopf_wird_nicht_von_rails_ujs_gesperrt
    my_page_blocks(@user, :quick_time_entry)
    get '/my/page'
    assert_select '#block-quick_time_entry .ta-submit input[type=submit]'
    assert_select '#block-quick_time_entry .ta-submit input[data-disable-with]', false
  end

  # Vorgaben und eigene Dauer: gebucht wird das versteckte Feld, das Eingabefeld
  # daneben ist leer und trägt keinen Namen (sonst kämen zwei Werte für hours an)
  def test_eigene_dauer_ist_ein_eigenes_leeres_feld
    my_page_blocks(@user, :quick_time_entry)
    get '/my/page'
    assert_select '#block-quick_time_entry input[type=hidden][name=hours].ta-hours'
    assert_select '#block-quick_time_entry .ta-duration-presets .ta-duration-choice', 4
    assert_select '#block-quick_time_entry .ta-duration-choice[aria-pressed=true]', 1
    assert_select '#block-quick_time_entry input.ta-hours-custom[placeholder]:not([name]):not([value])'
  end

  # --- Anschluss an Work Hours (dev/run-tests.sh mit WITH_WORK_HOURS=1) -------

  # Unter den Wochenstunden von Work Hours steht, was als Vorschlag wartet
  def test_wochenstunden_zeigen_vorschlaege
    skip 'Plugin Work Hours nicht installiert' unless RedmineTimeAutopilot::WorkHours.installed?

    create_rule(user: @user, issue: Issue.find(1))
    create_draft(user: @user, spent_on: RedmineWorkHours::Calendar.week_start(@user.today), hours: 1.5)
    my_page_blocks(@user, :my_week)
    get '/my/page'
    assert_select '#block-my_week .ta-mw-pending', text: /1:30|1[,.]5/
    assert_select '#block-my_week .ta-mw-pending a[href^="/time_autopilot"]'
  end

  # … aber nicht in der Woche einer anderen Person
  def test_fremde_wochenstunden_ohne_vorschlaege
    skip 'Plugin Work Hours nicht installiert' unless RedmineTimeAutopilot::WorkHours.installed?

    create_rule(user: @user, issue: Issue.find(1))
    create_draft(user: @user, spent_on: RedmineWorkHours::Calendar.week_start(@user.today), hours: 1.5)
    my_page_blocks(@user, :my_week)
    post '/my/page', params: { settings: { my_week: { user_id: '3' } } }, xhr: true
    get '/my/page'
    assert_select '#block-my_week .wh-days'
    assert_select '#block-my_week .ta-mw-pending', 0
  end

  # Tagesziel der Seite „Zeiten“ aus der Arbeitszeit in Work Hours
  def test_seite_zeiten_nimmt_tagesziel_aus_work_hours
    skip 'Plugin Work Hours nicht installiert' unless RedmineTimeAutopilot::WorkHours.installed?

    get '/time_autopilot'
    assert_select 'a[href=?]', '/my/account#work-hours', text: /Arbeitszeit festlegen|Set working hours/
    RedmineWorkHours::Schedule.new(@user).update('1' => '8', '2' => '8', '3' => '8', '4' => '8', '5' => '6')
    assert_in_delta 38, RedmineTimeAutopilot::Week.new(@user.reload, week: MONDAY.iso8601).target_hours
  end

  # Ohne Work Hours: kein Tagesziel, kein Link ins Leere
  def test_seite_zeiten_ohne_work_hours_ohne_ziel
    skip 'Plugin Work Hours installiert' if RedmineTimeAutopilot::WorkHours.installed?

    get '/time_autopilot'
    assert_response :success
    assert_select 'a[href*="work-hours"]', 0
    assert_nil RedmineTimeAutopilot::WorkHours.schedule(@user)
  end

  def test_assets_nur_auf_meiner_seite
    get '/projects/ecookbook'
    assert_select 'link[href*="time_autopilot_blocks"]', 0
  end

  # „Nicht buchen“ zählt nicht als offen
  def test_link_auf_aufgewendete_zeit
    create_draft(user: @user, hours: 2, spent_on: @user.today)
    create_rule(user: @user, folder_list: ['privat'], target: 'skip')
    create_draft(user: @user, hours: 5, folder: 'privat', spent_on: @user.today)
    get '/time_entries'
    assert_includes response.body, 'ta-timelog-link'
    assert_match(/(Zeiten|Time): 2 h/, response.body)
  end

  # --- Zeit buchen ----------------------------------------------------------

  def test_buchen_mit_stunden_und_minuten
    issue = create_assigned_issue(@user)
    assert_difference -> { TimeEntry.count }, 1 do
      post '/time_autopilot/entries',
           params: { issue_id: issue.id, hours: '1:30', spent_on: @user.today.to_s,
                     activity_id: TimeEntryActivity.shared.active.first.id, comments: 'Schnell gebucht' }
    end
    assert_response :success
    entry = TimeEntry.order(:id).last
    assert_in_delta 1.5, entry.hours
    assert_equal [issue, @user, 'Schnell gebucht'], [entry.issue, entry.user, entry.comments]
    assert response.parsed_body['undo']
  end

  # Die Meldung nennt das Ticket; Nummer und Adresse kommen mit, damit das
  # Skript die Nummer verlinken kann
  def test_buchen_liefert_ticketnummer_und_adresse
    issue = create_assigned_issue(@user)
    post '/time_autopilot/entries', params: { issue_id: issue.id, hours: '1', spent_on: @user.today.to_s }
    assert_response :success
    body = response.parsed_body
    assert_equal({ 'label' => "##{issue.id}", 'url' => "/issues/#{issue.id}" }, body['issue'])
    assert_includes body['message'], "##{issue.id}"
  end

  def test_buchen_ohne_recht_verboten
    Role.find(1).remove_permission!(:log_time)
    issue = create_assigned_issue(@user)
    assert_no_difference -> { TimeEntry.count } do
      post '/time_autopilot/entries', params: { issue_id: issue.id, hours: '1', spent_on: @user.today.to_s }
    end
    assert_response 403
  end

  def test_fehlende_dauer_mit_fehler_und_link_zum_formular
    issue = create_assigned_issue(@user)
    post '/time_autopilot/entries', params: { issue_id: issue.id, hours: '', spent_on: @user.today.to_s }
    assert_response 422
    assert_equal "/issues/#{issue.id}/time_entries/new", response.parsed_body['form_url']
  end

  def test_rueckgaengig_nur_fuer_eigene_buchung
    issue = create_assigned_issue(@user)
    own = create_time_entry(@user, issue, hours: 1, spent_on: @user.today)
    foreign = create_time_entry(User.find(3), issue, hours: 1, spent_on: @user.today)
    delete "/time_autopilot/entries/#{foreign.id}"
    assert_response 404
    delete "/time_autopilot/entries/#{own.id}"
    assert_response :success
    assert_not TimeEntry.exists?(own.id)
  end

  def test_suche_liefert_projekt_und_kachel
    issue = create_assigned_issue(@user, subject: 'Kategorieseiten schneller laden')
    get '/time_autopilot/entries/issues', params: { q: 'kategorieseiten' }
    hit = response.parsed_body.detect { |entry| entry['id'] == issue.id }
    assert_equal ['Kategorieseiten schneller laden', issue.project.name], [hit['subject'], hit['project']]
    assert_includes hit['tile'], 'ta-project-tile'
  end

  def test_taetigkeiten_des_projekts
    issue = create_assigned_issue(@user)
    get '/time_autopilot/entries/activities', params: { issue_id: issue.id }
    assert_equal issue.project.activities.map(&:id), response.parsed_body.map { |activity| activity['id'] }
  end

  def test_ohne_anmeldung_kein_zugriff
    reset!
    get '/time_autopilot/entries/issues', params: { q: 'x' }, xhr: true
    assert_response 401
  end
end
