# Your project: the pledge you signed at the end of onboarding, and setting up to build it.
class ProjectsController < ApplicationController
  before_action :require_project, only: %i[show update hours new add open dismiss_moment]

  # ?step= opens one of the setup steps you can still do (otherwise it's the first one left); ?edit=pace, your pace;
  # ?edit=tool, your tool; ?edit=extension, asking for more time (ExtensionsController).
  # ?refresh=1 asks Hackatime for your projects again.
  def show
    @step = params[:step]
    @editing_pace = params[:edit] == "pace"
    @editing_tool = params[:edit] == "tool"
    @asking_extension = params[:edit] == "extension"
    @refresh_hackatime = params[:refresh].present?
    flash.now[:clippy] = "hop" if auto_link_hackatime_project(refresh: @refresh_hackatime)
    @refresh_hackatime = false if @project.available_hackatime_projects # just asked: the projects step can use that
    current_user.sync_streak_if_stale!
  end

  # Your hours, for the pomodoro to keep up to date (and, before you've linked a Hackatime project, for your project
  # page to notice when one links itself); ?refresh=1 asks Hackatime now, otherwise a sync's queued if it's time.
  def hours
    flash[:clippy] = "hop" if auto_link_hackatime_project(refresh: params[:refresh].present?)
    current_user.sync_streak_if_stale! unless params[:refresh].present?
    hours = @project.hours_logged(refresh: params[:refresh].present?)
    render json: { hours:, label: helpers.project_hours_label(@project, hours), tracking: @project.tracking?,
                   checked_at: Time.current.iso8601 }
  end

  # Signing the pledge (the onboarding controller posts it once the ceremony's done). Once you've pledged, going
  # through onboarding again leaves your pledge alone and takes you back to your project; you change your tool and
  # pace there.
  def create
    return head :unauthorized unless signed_in?

    if (project = current_user.project)
      return render json: { location: accept_pending_buddy_invite(project) ? buddy_path : project_path }
    end

    # The console you pledge for is yours (User::Shopper), whichever project you're on.
    pledge = pledge_params
    current_user.prize = pledge[:prize] if pledge.key?(:prize)
    current_user.pledging = true
    project = current_user.projects.build(pledge.except(:prize).merge(signed_on: Date.current))
    valid = [ current_user.valid?, project.valid? ].all?
    current_user.errors.each { |error| project.errors.add(error.attribute, error.message) }
    if valid && Project.transaction { current_user.save! && project.save! }
      current_user.switch_to!(project)
      PostHog.capture(
        distinct_id: current_user.posthog_distinct_id,
        event: "project_pledged"
      ) if Rails.configuration.x.posthog_configured

      render json: { location: accept_pending_buddy_invite(project) ? buddy_path : project_path }, status: :created
    else
      render json: { errors: project.errors.full_messages }, status: :unprocessable_entity
    end
  end

  # Another project: what you're making and in what. Your pace and when you build carry over from the one you're on
  # (change them on its page), and so does the console you're working towards, which is yours.
  def new
    answer_new_game_moment(params[:from])
    @new_project = Project.new(user: current_user, pace_minutes: @project.pace_minutes, build_time: @project.build_time)
  end

  # "Not now", to Clippy asking if you'd start a new game: he doesn't ask about that again.
  def dismiss_moment
    answer_new_game_moment(params[:key])
    redirect_to project_path
  end

  def add
    @new_project = Project.new(new_project_params.merge(user: current_user, pace_minutes: @project.pace_minutes,
                                                        build_time: @project.build_time, signed_on: Date.current))
    if @new_project.save
      current_user.switch_to!(@new_project)
      PostHog.capture(
        distinct_id: current_user.posthog_distinct_id,
        event: "project_added",
        properties: { projects: current_user.projects.size }
      ) if Rails.configuration.x.posthog_configured

      flash[:clippy] = "congratulate"
      redirect_to project_path
    else
      render :new, status: :unprocessable_entity
    end
  end

  # One of your projects, from its sheet tab: it's the one you're on now.
  def open
    project = current_user.projects.find(params[:id])
    current_user.switch_to!(project)
    redirect_to project_path
  end

  # Ticking off a setup step, or changing your project. Clippy hops for each one, and congratulates you when you're
  # through setup.
  def update
    if setup_params.key?(:hackatime_project_names) || (@project.hackatime_linked? && @project.hackatime_projects.none?)
      @project.available_hackatime_projects = hackatime_projects
    end
    was_finished = @project.setup_finished?
    if @project.update(setup_params)
      setup_completed = @project.setup_finished? && !was_finished
      PostHog.capture(
        distinct_id: current_user.posthog_distinct_id,
        event: "project_setup_completed"
      ) if setup_completed && Rails.configuration.x.posthog_configured

      flash[:clippy] = setup_completed ? "congratulate" : "hop"
      redirect_to project_path
    else
      @step = "repo" if @project.errors[:repo_url].any?
      @step = "hackatime_project" if @project.errors[:hackatime_projects].any?
      @editing_tool = @project.errors[:tool].any? || @project.errors[:tool_name].any?
      render :show, status: :unprocessable_entity
    end
  end

  private
    def answer_new_game_moment(key)
      return unless key.to_s.match?(ProjectsHelper::NEW_GAME_MOMENT)

      current_user.update!(new_game_prompts_seen: (current_user.new_game_prompts_seen | [ key ]))
    end

    # Someone followed a buddy invite before they had a project (BuddyInvitesController): now they do, pair them.
    def accept_pending_buddy_invite(project)
      code = session.delete(:buddy_code)
      inviter = Project.find_by(buddy_code: code) if code
      inviter && project.pair_with(inviter).persisted?
    end

    def require_project
      @project = current_user&.project
      redirect_to onboarding_path unless @project
    end

    # What's on Hackatime for you to pick from, or nil if it can't say right now.
    def hackatime_projects(refresh: false)
      Hackatime.projects(current_user, refresh:)
    rescue Hackatime::NotLinked, Hackatime::Expired, Hackatime::Unavailable
      nil
    end

    # Before you've picked a Hackatime project, links the first new one you log time on (Project#auto_link_hackatime_project).
    # Notes what Hackatime has for you to pick from too (left unknown if it can't say right now). Returns the name it
    # linked, if it did.
    def auto_link_hackatime_project(refresh: false)
      return unless @project.hackatime_linked? && @project.hackatime_projects.none?

      @project.available_hackatime_projects = Hackatime.projects(current_user, refresh:)
      name = @project.auto_link_hackatime_project(@project.available_hackatime_projects)
      PostHog.capture(
        distinct_id: current_user.posthog_distinct_id,
        event: "hackatime_project_auto_linked"
      ) if name && Rails.configuration.x.posthog_configured
      name
    rescue Hackatime::NotLinked, Hackatime::Expired, Hackatime::Unavailable
      nil
    end

    def pledge_params
      params.expect(project: %i[tool tool_name idea prize pace_minutes build_time])
    end

    # A tool from the list is named as the list names it; under Other, it's what you typed.
    def new_project_params
      attributes = params.expect(project: %i[tool tool_name idea])
      listed = helpers.onboarding_tools.find { |tool| tool[:id] == attributes[:tool] && tool[:id] != "other" }
      attributes[:tool_name] = listed[:name] if listed
      attributes
    end

    def setup_params
      params.expect(project: [ :name, :tool, :tool_name, :screenshot, :repo_url, :repo_later, :pace_minutes, :party_queued, :buddy_invited,
                               :buddy_skipped, :hackatime_auto_linked, hackatime_project_names: [] ])
    end
end
