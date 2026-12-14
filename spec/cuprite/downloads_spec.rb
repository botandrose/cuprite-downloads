# frozen_string_literal: true

require "tmpdir"

Capybara.save_path = Pathname.new(Dir.mktmpdir)
Capybara.register_driver(:waiting) { Class.new(Capybara::Driver::Base) { def wait? = true }.new }
Capybara.default_driver = :waiting

RSpec.describe Capybara::Cuprite::Downloads do
  subject(:downloads) { described_class.new }

  before { downloads.reset }

  def later(&block)
    @threads = [*@threads, Thread.new { sleep 0.2; block.call }]
  end

  after { @threads&.each(&:join) }

  it "returns a finished download" do
    downloads.pathname.join("report.csv").write("a,b")

    expect(downloads["report.csv"].read).to eq("a,b")
  end

  it "waits for a download to arrive" do
    later { downloads.pathname.join("report.csv").write("a,b") }

    expect(downloads["report.csv", wait: 2].read).to eq("a,b")
  end

  it "waits out Chrome's empty placeholder until the download is renamed over it" do
    downloads.pathname.join("auditions.zip.crdownload").write("zipped")
    downloads.pathname.join("auditions.zip").write("")
    later { File.rename(downloads.pathname.join("auditions.zip.crdownload"), downloads.pathname.join("auditions.zip")) }

    expect(downloads["auditions.zip", wait: 2].read).to eq("zipped")
  end

  it "raises while the download is still in progress" do
    downloads.pathname.join("auditions.zip.crdownload").write("zip")
    downloads.pathname.join("auditions.zip").write("")

    expect { downloads["auditions.zip", wait: 0.3] }.to raise_error(described_class::NotFound, "auditions.zip is still downloading")
  end

  it "raises when the download never arrives" do
    expect { downloads["report.csv", wait: 0.3] }.to raise_error(described_class::NotFound, /Couldn't find report.csv/)
  end
end
