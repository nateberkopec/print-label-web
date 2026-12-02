# frozen_string_literal: true

require "base64"
require "json"
require "sinatra/base"

require_relative "../lib/print_label_web/bitmap"
require_relative "../lib/print_label_web/fonts"
require_relative "../lib/print_label_web/image_processor"
require_relative "../lib/print_label_web/printer"
require_relative "../lib/print_label_web/raster_job"
require_relative "../lib/print_label_web/tape"
require_relative "../lib/print_label_web/text_renderer"

module PrintLabelWeb
  class Server < Sinatra::Base
    MAX_UPLOAD_BYTES = 10 * 1024 * 1024

    set :root, File.expand_path("..", __dir__)
    set :views, File.join(settings.root, "views")
    set :public_folder, File.join(settings.root, "public")
    set :host_authorization, {permitted_hosts: []}

    def self.default_printer
      @default_printer ||= Printer.new(
        ip: ENV.fetch("PRINTER_IP", "192.168.1.86"),
        port: ENV.fetch("PRINTER_PORT", "9100").to_i,
        dry_run: ENV["PRINTER_DRY_RUN"] == "1"
      )
    end

    def self.default_tape_width
      Tapes.find(ENV.fetch("DEFAULT_TAPE_WIDTH", "12")).width
    rescue ArgumentError
      12.0
    end

    helpers do
      def printer
        settings.respond_to?(:printer) ? settings.printer : Server.default_printer
      end

      def json_response(status_code, payload)
        status status_code
        content_type :json
        JSON.generate(payload)
      end

      def parse_payload
        return params unless request.media_type == "application/json"

        parse_json_body
      rescue JSON::ParserError => e
        raise ArgumentError, "Invalid JSON: #{e.message}"
      end

      def parse_json_body
        raw = request.body.read(MAX_UPLOAD_BYTES + 1).to_s
        raise ArgumentError, "Request body exceeds 10 MiB limit" if raw.bytesize > MAX_UPLOAD_BYTES

        raw.empty? ? {} : JSON.parse(raw)
      end

      def build_bitmaps(payload, tape)
        mode = payload["mode"].to_s
        if mode == "image" || payload["image"] || payload["images"]
          build_image_bitmaps(payload, tape)
        else
          build_text_bitmaps(payload, tape)
        end
      end

      def build_text_bitmaps(payload, tape)
        font = Fonts.find(payload["font"])
        lines = extract_lines(payload)
        raise ArgumentError, "Enter at least one label to print" if lines.empty?

        lines.map { |line| TextRenderer.render(line, tape: tape, font: font) }
      end

      def extract_lines(payload)
        raw = payload["labels"] || payload["text"]
        items = raw.is_a?(Array) ? raw : raw.to_s.lines
        items.map { |line| line.to_s.strip }.reject(&:empty?)
      end

      def build_image_bitmaps(payload, tape)
        dither = payload["dither"] || "atkinson"
        threshold = payload["threshold"] ? payload["threshold"].to_i : 128
        invert = truthy?(payload["invert"])
        raw_images = extract_image_bytes(payload)
        raise ArgumentError, "Choose an image to print" if raw_images.empty?

        raw_images.map do |bytes|
          ImageProcessor.process(bytes, tape: tape, dither: dither, threshold: threshold, invert: invert)
        end
      end

      def extract_image_bytes(payload)
        return payload["images"].map { |enc| decode_base64_image(enc) } if payload["images"].is_a?(Array)

        single = extract_single_image(payload["image"])
        single ? [single] : []
      end

      def extract_single_image(value)
        return read_uploaded_file(value[:tempfile]) if value.is_a?(Hash) && value[:tempfile]
        return decode_base64_image(value) if value.is_a?(String) && !value.empty?

        nil
      end

      def read_uploaded_file(tempfile)
        data = tempfile.read(MAX_UPLOAD_BYTES + 1)
        raise ArgumentError, "Image exceeds 10 MiB limit" if data && data.bytesize > MAX_UPLOAD_BYTES

        data
      end

      def decode_base64_image(encoded)
        stripped = encoded.to_s.sub(/\Adata:[^;]+;base64,/, "")
        Base64.strict_decode64(stripped)
      rescue ArgumentError
        Base64.decode64(stripped)
      end

      def truthy?(val)
        val == true || val.to_s == "true" || val.to_s == "1"
      end

      def serialize_preview(bitmaps, tape)
        {
          tape: tape.to_h,
          labels: bitmaps.each_with_index.map do |bm, idx|
            {
              index: idx,
              width_px: bm.width,
              height_px: bm.height,
              length_mm: bm.length_mm,
              png_base64: Base64.strict_encode64(bm.to_png)
            }
          end
        }
      end

      def handle_print_request
        tape, bitmaps = render_request_bitmaps
        result = printer.send_job(RasterJob.build(bitmaps, tape: tape))
        json_response(200, {labels: bitmaps.length, tape_width: tape.width}.merge(result))
      rescue ArgumentError => e
        json_response(400, {error: e.message})
      rescue PrinterError => e
        json_response(502, {error: e.message})
      end

      def render_request_bitmaps
        payload = parse_payload
        tape = Tapes.find(payload["tape_width"] || Server.default_tape_width)
        [tape, build_bitmaps(payload, tape)]
      end
    end

    get "/" do
      @tapes = Tapes::ALL
      @fonts = Fonts::ALL
      @default_tape_width = Server.default_tape_width
      @printer_ip = printer.ip
      @dry_run = printer.dry_run
      erb :index
    end

    get "/health" do
      status 204
    end

    get "/api/status" do
      json_response(200, {
        online: printer.reachable?,
        ip: printer.ip,
        dry_run: printer.dry_run
      })
    end

    post "/api/preview" do
      tape, bitmaps = render_request_bitmaps
      json_response(200, serialize_preview(bitmaps, tape))
    rescue ArgumentError => e
      json_response(400, {error: e.message})
    end

    post "/api/print" do
      handle_print_request
    end

    # Compatibility endpoint matching print-label's HTTP server
    post "/print" do
      handle_print_request
    end
  end
end
