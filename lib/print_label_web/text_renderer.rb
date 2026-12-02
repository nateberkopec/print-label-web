# frozen_string_literal: true

require "cgi"
require "vips"
require_relative "bitmap"
require_relative "fonts"
require_relative "tape"

module PrintLabelWeb
  class TextRenderer
    DPI = 360
    DEFAULT_MARGIN = 14
    VERTICAL_PADDING = 4

    def self.render(text, tape:, font: Fonts.find("sans"), margin: DEFAULT_MARGIN)
      new(tape: tape, font: font, margin: margin).render(text)
    end

    def initialize(tape:, font:, margin: DEFAULT_MARGIN)
      @tape = tape
      @font = font
      @margin = margin
    end

    def render(text)
      cleaned = text.to_s.strip
      raise ArgumentError, "Label text must not be blank" if cleaned.empty?

      glyphs = render_fitted_glyphs(CGI.escapeHTML(cleaned))
      compose_bitmap(glyphs)
    end

    private

    def render_fitted_glyphs(escaped_text)
      max_height = [@tape.printable_pixels - VERTICAL_PADDING, 12].max
      best_size = find_best_point_size(escaped_text, max_height)
      render_text_mask(escaped_text, best_size)
    end

    def find_best_point_size(escaped_text, max_height)
      low = 4
      high = [max_height, 120].min
      best = low

      while low <= high
        mid = (low + high) / 2
        if render_text_mask(escaped_text, mid).height <= max_height
          best = mid
          low = mid + 1
        else
          high = mid - 1
        end
      end

      best
    end

    def render_text_mask(escaped_text, point_size)
      Vips::Image.text(
        escaped_text,
        font: @font.pango_desc(point_size),
        dpi: DPI,
        align: :centre
      )
    end

    def compose_bitmap(glyphs)
      target_h = @tape.printable_pixels
      clipped = (glyphs.height > target_h) ? glyphs.crop(0, 0, glyphs.width, target_h) : glyphs
      canvas_w = clipped.width + (@margin * 2)
      top = (target_h - clipped.height) / 2

      # Vips::Image.text produces white-on-black alpha mask (255 = ink, 0 = background).
      # Threshold ink >= 128 to black (0) and background to white (255).
      black_on_white = (clipped >= 128).ifthenelse(0, 255).cast(:uchar)
      canvas = black_on_white.embed(@margin, top, canvas_w, target_h, extend: :background, background: [255])

      Bitmap.new(width: canvas_w, height: target_h, pixels: canvas.write_to_memory)
    end
  end
end
