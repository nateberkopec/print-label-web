# frozen_string_literal: true

require "base64"
require "json"
require "socket"
require_relative "test_helper"

class ServerTest < Minitest::Test
  include Rack::Test::Methods

  def app
    @app ||= Class.new(PrintLabelWeb::Server) do
      set :printer, PrintLabelWeb::Printer.new(ip: "127.0.0.1", port: 9100, dry_run: true)
    end
  end

  def test_index_renders_successfully
    get "/"
    assert_equal 200, last_response.status
    assert_includes last_response.body, "Label Printer"
    assert_includes last_response.body, "Brother PT-P900W"
  end

  def test_health_returns_204
    get "/health"
    assert_equal 204, last_response.status
  end

  def test_status_reports_dry_run
    get "/api/status"
    assert_equal 200, last_response.status
    body = JSON.parse(last_response.body)
    assert_equal true, body["dry_run"]
    assert_equal true, body["online"]
  end

  def test_preview_text_returns_base64_pngs
    post "/api/preview", JSON.generate(labels: ["Birdie", "Sky"], tape_width: 12, font: "serif"),
      {"CONTENT_TYPE" => "application/json"}

    assert_equal 200, last_response.status
    body = JSON.parse(last_response.body)
    assert_equal 2, body["labels"].length
    assert_equal 150, body["labels"].first["height_px"]
    png = Base64.strict_decode64(body["labels"].first["png_base64"])
    assert_equal "\x89PNG".b, png.byteslice(0, 4)
  end

  def test_preview_image_via_json_base64
    grad = Vips::Image.grey(60, 60, uchar: true).write_to_buffer(".png")
    post "/api/preview", JSON.generate(
      mode: "image",
      image: Base64.strict_encode64(grad),
      tape_width: 9,
      dither: "atkinson"
    ), {"CONTENT_TYPE" => "application/json"}

    assert_equal 200, last_response.status
    body = JSON.parse(last_response.body)
    assert_equal 1, body["labels"].length
    assert_equal 106, body["labels"].first["height_px"]
  end

  def test_print_endpoint_sends_job_to_tcp_socket
    tcp_server = TCPServer.new("127.0.0.1", 0)
    port = tcp_server.addr[1]
    received = nil
    reader = Thread.new do
      client = tcp_server.accept
      received = client.read
      client.close
    end

    @app = Class.new(PrintLabelWeb::Server) do
      set :printer, PrintLabelWeb::Printer.new(ip: "127.0.0.1", port: port, dry_run: false)
    end

    post "/print", JSON.generate(labels: ["Kitchen"], tape_width: 12),
      {"CONTENT_TYPE" => "application/json"}

    reader.join(5)
    tcp_server.close

    assert_equal 200, last_response.status
    body = JSON.parse(last_response.body)
    assert_equal 1, body["labels"]
    assert_equal false, body["dry_run"]
    assert_equal body["bytes"], received.bytesize
    assert_equal 0x1a, received.getbyte(-1)
  end

  def test_invalid_tape_width_returns_400
    post "/api/preview", JSON.generate(labels: ["Test"], tape_width: 99),
      {"CONTENT_TYPE" => "application/json"}

    assert_equal 400, last_response.status
    assert_includes JSON.parse(last_response.body)["error"], "Unsupported tape width"
  end

  def test_blank_label_returns_400
    post "/api/print", JSON.generate(text: "   \n  ", tape_width: 12),
      {"CONTENT_TYPE" => "application/json"}

    assert_equal 400, last_response.status
  end

  def test_pwa_manifest_and_assets_are_served
    get "/"
    assert_includes last_response.body, 'rel="manifest" href="/manifest.webmanifest"'
    assert_includes last_response.body, 'name="apple-mobile-web-app-capable" content="yes"'
    assert_includes last_response.body, 'rel="apple-touch-icon" sizes="180x180" href="/icons/icon-180.png"'

    get "/manifest.webmanifest"
    assert_equal 200, last_response.status
    manifest = JSON.parse(last_response.body)
    assert_equal "standalone", manifest["display"]
    assert_equal "Labels", manifest["short_name"]

    get "/sw.js"
    assert_equal 200, last_response.status

    %w[/icons/icon.svg /icons/icon-180.png /icons/icon-192.png /icons/icon-512.png].each do |path|
      get path
      assert_equal 200, last_response.status, "Expected 200 for #{path}"
    end
  end
end
