# frozen_string_literal: true

module RedmineTimeAutopilot
  # Stylesheet und Script der Widgets nur auf „Meine Seite“; Link auf
  # „Aufgewendete Zeit“; wartende Vorschläge unter dem Block „Wochenstunden“
  # von Work Hours
  class Hooks < Redmine::Hook::ViewListener
    def view_work_hours_my_week_bottom(context = {})
      week = context[:week]
      return '' unless week&.own? && User.current.allowed_to_globally?(:log_time)

      context[:hook_caller].send(:render, partial: 'time_autopilot/week_pending', locals: { week: week })
    end

    def view_layouts_base_html_head(context = {})
      controller = context[:controller]
      if controller.is_a?(MyController) && controller.action_name == 'page'
        safe_join([
          stylesheet_link_tag('time_autopilot_blocks', plugin: 'redmine_time_autopilot'),
          javascript_include_tag('time_autopilot_blocks', plugin: 'redmine_time_autopilot', defer: true)
        ], "\n")
      elsif controller.is_a?(TimelogController) && controller.action_name == 'index' && User.current.allowed_to_globally?(:log_time)
        context[:hook_caller].send(:render, partial: 'time_autopilot/timelog_link')
      else
        ''
      end
    end
  end
end
