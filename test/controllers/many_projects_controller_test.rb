require "test_helper"

# Starting another project from the + on the sheet tabs, and moving between your projects' tabs.
class ManyProjectsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:orpheus)
    @first = projects(:orpheus)
    sign_in_as(mock_hack_club_auth(uid: @user.hca_id, slack_id: "U0ORPHEUS"))
  end

  test "the + starts another project, with your pace and when you build carried over" do
    get project_path
    assert_select ".sheet-tabs a.sheet-tabs__round-button[href=?]", new_project_path
    assert_select ".sheet-tab--project", count: 0, text: nil # one project: still "My project"

    get new_project_path
    assert_response :success
    assert_select "input[type=radio][name='project[tool]']", count: Project::TOOLS.size

    assert_difference -> { @user.projects.count } do
      post projects_path, params: { project: { tool: "figma", tool_name: "anything", idea: "a racing game" } }
    end
    assert_redirected_to project_path
    added = @user.projects.last
    assert_equal [ "figma", "Figma", "a racing game", @first.pace_minutes, @first.build_time, Date.current ],
                 added.values_at(:tool, :tool_name, :idea, :pace_minutes, :build_time, :signed_on)
    assert_equal added, @user.reload.project, "it's the one you're on now"

    follow_redirect!
    assert_select ".sheet-tab--project", count: 2
    assert_select ".sheet-tab--project[aria-current=page]", text: /A racing game in Figma/
  end

  test "under Other the tool is what you typed, and something missing sends the form back" do
    post projects_path, params: { project: { tool: "other", tool_name: "Google Slides", idea: "a maze" } }
    assert_equal "Google Slides", @user.projects.last.tool_name

    assert_no_difference -> { @user.projects.count } do
      post projects_path, params: { project: { tool: "figma", idea: "" } }
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert]", /Idea can't be blank/
  end

  test "a project's tab opens it, and someone else's isn't yours to open" do
    second = @user.projects.create!(tool: "email", tool_name: "Email", idea: "a mystery", pace_minutes: 20,
                                    build_time: "evening", signed_on: Date.current)
    get open_project_path(@first)
    assert_redirected_to project_path
    assert_equal @first, @user.reload.project
    follow_redirect!
    assert_select ".sheet-tab--project[aria-current=page]", text: /#{@first.title}/
    assert_select ".sheet-tab--project[href=?]", open_project_path(second)

    get open_project_path(projects(:ana))
    assert_response :not_found
    assert_equal @first, @user.reload.project
  end

  private
    def sign_in_as(_auth)
      post "/auth/hackclub"
      follow_redirect!
    end
end
