# frozen_string_literal: true

require "vips"

module PrintLabelWeb
  # 1-bit monochrome bitmap stored as 8-bit grayscale bytes (0 = black ink, 255 = blank).
  class Bitmap
    DPI = 360.0
    MM_PER_INCH = 25.4

    attr_reader :width, :height, :pixels

    def initialize(width:, height:, pixels:)
      expected = width * height
      if pixels.bytesize != expected
        raise ArgumentError, "Expected #{expected} bytes for #{width}x#{height} bitmap, got #{pixels.bytesize}"
      end

      @width = width
      @height = height
      @pixels = pixels.b
    end

    def black?(x, y)
      @pixels.getbyte((y * @width) + x) == 0
    end

    def length_mm
      (@width / DPI * MM_PER_INCH).round(1)
    end

    def to_png
      image = Vips::Image.new_from_memory(pixels, @width, @height, 1, :uchar)
      image.write_to_buffer(".png")
    end
  end
end
