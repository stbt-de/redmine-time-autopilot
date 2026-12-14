# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# Widget „Zeit buchen“ (bis 1.3 in Dashboard Blocks)
class WidgetsDataTest < ActiveSupport::TestCase
  include RedmineTimeAutopilot::TestHelper

  fixtures(*FIXTURES, :groups_users)

  def setup
    @user = User.find(2) # jsmith, Manager in Projekt 1
    User.current = @user
    Issue.where(assigned_to_id: @user.id).update_all(assigned_to_id: nil)
  end


  # --- Zeit buchen: Suche ---------------------------------------------------

  def test_suche_nach_nummer_titel_und_projekt
    issue = create_assigned_issue(@user, subject: 'Versandarten nach Gewicht')
    quick = RedmineTimeAutopilot::QuickTimeEntry.new(@user)

    assert_equal issue, quick.search("##{issue.id}").first
    assert_includes quick.search('versandarten gewicht'), issue
    assert_includes quick.search("#{Project.find(1).name} versand"), issue
  end

  def test_suche_ohne_geschlossene_und_ohne_buchungsrecht
    closed = create_assigned_issue(@user, subject: 'Geschlossenes Zielticket', status: IssueStatus.find(5))
    # Projekt 2 (OnlineStore): jsmith ist dort nicht Mitglied, Projekt ist privat
    foreign = Issue.create!(project: Project.find(2), tracker: Project.find(2).trackers.first, author: User.find(1),
                            subject: 'Fremdes Zielticket', priority: IssuePriority.first)
    results = RedmineTimeAutopilot::QuickTimeEntry.new(@user).search('Zielticket')

    assert_not_includes results, closed
    assert_not_includes results, foreign
  end

  def test_zuletzt_gebuchte_tickets_neueste_zuerst
    TimeEntry.where(user_id: @user.id).delete_all
    first = create_assigned_issue(@user)
    second = create_assigned_issue(@user)
    create_time_entry(@user, first, hours: 1, spent_on: @user.today - 2)
    create_time_entry(@user, second, hours: 1, spent_on: @user.today - 1)
    create_time_entry(@user, first, hours: 1, spent_on: @user.today - 3)

    assert_equal [second, first], RedmineTimeAutopilot::QuickTimeEntry.new(@user).recent_issues
  end
end
