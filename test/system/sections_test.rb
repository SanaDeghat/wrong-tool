require "application_system_test_case"

class SectionsTest < ApplicationSystemTestCase
  test "cells in table rows land on the right address" do
    visit "/#how-it-works"
    all(".how-it-works__step--item")[2].click

    assert_selection "C10", formula: "Put it in a git repo"
  end

  test "how it works numbers its steps and links the hour trackers" do
    visit "/#how-it-works"
    assert_selector ".how-it-works__number--step", count: 4
    assert_text "Submit your repo and hours by feb 28."
    new_window = window_opened_by { click_link "Lapse ↗" } # not covered by the repo table beside it
    assert_equal "https://lapse.hackclub.com/", within_window(new_window) { current_url }
    new_window.close

    within(all(".how-it-works__detail--item")[1]) do
      assert_link "Hackatime", href: "https://hackatime.hackclub.com/"
      assert_link "Lapse", href: "https://lapse.hackclub.com/"
    end
    assert_link "Hackatime ↗", href: "https://hackatime.hackclub.com/"
    assert_link "Lapse ↗", href: "https://lapse.hackclub.com/"
  end

  test "the hero's prize shelf and card are cells with formulas, and no hours" do
    visit root_path
    find(".hero__marquee").click
    assert_selection "B13", formula: "=IF(built(game), MAIL(prize))"

    find(".hero__first-head").click
    assert_selection "I2", formula: "=FIRST(game)"

    find(".hero__pick-head").click
    assert_selection "B14", formula: "=KEEP(going)"

    find(".hero__pick-prize", text: "PS5").click
    find(".hero__pick-card").click
    assert_selection "I15", formula: '=NEEDS("25+ strangers")'

    assert_no_text(/\bhours?\b/i)
  end

  test "the FAQ answers the common questions, with links" do
    visit "/#faq"
    assert_selector ".faq__question--item", count: 8
    assert_selector ".faq__answer--item", text: "feb 28."

    within(all(".faq__answer--item")[3]) do
      assert_link "Hackatime", href: "https://hackatime.hackclub.com/"
      assert_link "Lapse", href: "https://lapse.hackclub.com/"
    end
    assert_link "Hack Club Slack", href: "https://hackclub.com/slack/"
  end

  test "every sheet ends with the footer, two rows below its content" do
    { "hero" => "B22", "how-it-works" => "B21", "ideas" => "B22", "examples" => "B25", "faq" => "B23" }.each do |section, address|
      visit "/##{section}"
      find("##{section} .sheet-footer__text").click
      assert_selection address, formula: "Made with ♥ by teenagers, for teenagers at Hack Club — a 501(c)(3) nonprofit and a network of 100k+ technical high schoolers."
    end

    find("#faq .sheet-footer__links a", text: "slack").click
    assert_selection "B25", formula: '=HYPERLINK("https://hackclub.com/slack/", "slack")'
  end

  test "the hero leads with the program name" do
    visit root_path
    find(".hero__name").click
    assert_selection "B3", formula: '=YSWS("wrong tool")'
  end

  private
    def assert_selection(address, formula:)
      assert_selector "[data-cell-selection-target=nameBox]", exact_text: address
      assert_equal formula, find("[data-cell-selection-target=formula]", visible: :all).text(:all)
    end
end
