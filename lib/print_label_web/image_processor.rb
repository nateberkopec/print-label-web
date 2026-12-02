# frozen_string_literal: true

require "vips"
require_relative "bitmap"
require_relative "tape"

module PrintLabelWeb
  class ImageProcessor
    DITHER_MODES = %w[atkinson floyd_steinberg threshold].freeze
    MAX_WIDTH_PX = 4000

    ATKINSON_OFFSETS = [
      [1, 0, 1], [2, 0, 1],
      [-1, 1, 1], [0, 1, 1], [1, 1, 1],
      [0, 2, 1]
    ].freeze

    FLOYD_OFFSETS = [
      [1, 0, 7],
      [-1, 1, 3], [0, 1, 5], [1, 1, 1]
    ].freeze

    def self.process(bytes, tape:, dither: "atkinson", threshold: 128, invert: false)
      new(tape: tape, dither: dither, threshold: threshold, invert: invert).process(bytes)
    end

    def initialize(tape:, dither: "atkinson", threshold: 128, invert: false)
      @tape = tape
      @dither = validate_dither(dither)
      @threshold = threshold.to_i.clamp(1, 254)
      @invert = invert
    end

    def process(bytes)
      raise ArgumentError, "Image data is empty" if bytes.nil? || bytes.empty?

      gray = load_and_resize(bytes)
      mono_bytes = binarize(gray.write_to_memory, gray.width, gray.height)
      Bitmap.new(width: gray.width, height: gray.height, pixels: mono_bytes)
    rescue Vips::Error => e
      raise ArgumentError, "Could not read image: #{e.message.lines.first&.strip}"
    end

    private

    def validate_dither(mode)
      value = mode.to_s
      return "atkinson" if value.empty?
      return value if DITHER_MODES.include?(value)

      raise ArgumentError, "Unsupported dither mode: #{value}"
    end

    def load_and_resize(bytes)
      image = Vips::Image.new_from_buffer(bytes, "")
      image = image.autorot
      image = image.flatten(background: [255, 255, 255]) if image.has_alpha?

      scale = @tape.printable_pixels.to_f / image.height
      resized = image.resize(scale, kernel: :lanczos3)
      resized = adjust_dimensions(resized)

      gray = resized.colourspace(:b_w)[0]
      gray = gray.invert if @invert
      gray.cast(:uchar)
    end

    def adjust_dimensions(image)
      target_h = @tape.printable_pixels
      if image.height != target_h
        image = image.crop(0, 0, image.width, [image.height, target_h].min)
        image = image.embed(0, 0, image.width, target_h, extend: :background, background: [255, 255, 255]) if image.height < target_h
      end
      return image if image.width <= MAX_WIDTH_PX

      image.crop(0, 0, MAX_WIDTH_PX, target_h)
    end

    def binarize(raw_bytes, width, height)
      return apply_threshold(raw_bytes) if @dither == "threshold"

      offsets = (@dither == "floyd_steinberg") ? FLOYD_OFFSETS : ATKINSON_OFFSETS
      divisor = (@dither == "floyd_steinberg") ? 16.0 : 8.0
      diffuse_error(raw_bytes.bytes.map(&:to_f), width, height, offsets, divisor)
    end

    def apply_threshold(raw_bytes)
      out = raw_bytes.bytes.map { |v| (v < @threshold) ? 0 : 255 }
      out.pack("C*")
    end

    def diffuse_error(buf, width, height, offsets, divisor)
      height.times do |y|
        row = y * width
        width.times do |x|
          idx = row + x
          old_val = buf[idx]
          new_val = (old_val < @threshold) ? 0.0 : 255.0
          buf[idx] = new_val
          distribute(buf, width, height, x, y, (old_val - new_val) / divisor, offsets)
        end
      end
      buf.map { |v| (v < 128.0) ? 0 : 255 }.pack("C*")
    end

    def distribute(buf, width, height, x, y, unit_err, offsets)
      offsets.each do |dx, dy, weight|
        nx = x + dx
        ny = y + dy
        next if nx < 0 || nx >= width || ny < 0 || ny >= height

        buf[(ny * width) + nx] += unit_err * weight
      end
    end
  end
end
