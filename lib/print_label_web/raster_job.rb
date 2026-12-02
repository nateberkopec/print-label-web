# frozen_string_literal: true

require_relative "tape"

module PrintLabelWeb
  # Encodes 1-bit monochrome Bitmaps into Brother PT-P900W raster TCP print jobs.
  # Matches Brother Raster Command Reference v1.02 and nateberkopec/print-label.
  class RasterJob
    BYTES_PER_LINE = 70
    DEFAULT_MARGIN_DOTS = 14

    def self.build(bitmaps, tape:, margin_dots: DEFAULT_MARGIN_DOTS)
      new(tape: tape, margin_dots: margin_dots).build(bitmaps)
    end

    def initialize(tape:, margin_dots: DEFAULT_MARGIN_DOTS)
      @tape = tape
      @margin_dots = margin_dots
    end

    def build(bitmaps)
      raise ArgumentError, "At least one label is required" if bitmaps.empty?

      buf = (+"").b
      write_initialization(buf)
      bitmaps.each_with_index do |bitmap, index|
        write_page(buf, bitmap, index, bitmaps.length)
      end
      buf
    end

    private

    def write_initialization(buf)
      buf << ("\x00".b * 200)
      buf << "\x1b\x40".b
    end

    def write_page(buf, bitmap, index, total)
      if bitmap.height != @tape.printable_pixels
        raise ArgumentError, "Bitmap height #{bitmap.height}px does not match #{@tape.label} (#{@tape.printable_pixels}px)"
      end

      write_page_header(buf, bitmap.width, page_role(index, total))
      write_raster_lines(buf, bitmap)
      buf << ((index == total - 1) ? "\x1a".b : "\x0c".b)
    end

    def page_role(index, total)
      return 2 if index == total - 1
      return 0 if index == 0

      1
    end

    def write_page_header(buf, raster_count, role)
      buf << "\x1b\x69\x61\x01".b
      buf << "\x1b\x69\x7a\xc4\x00".b
      buf << [@tape.media_byte, 0, raster_count, role, 0].pack("CCVCC")
      buf << "\x1b\x69\x4d\x40".b
      buf << "\x1b\x69\x41\x01".b
      buf << "\x1b\x69\x4b\x08".b
      buf << "\x1b\x69\x64".b
      buf << [@margin_dots].pack("v")
      buf << "\x4d\x00".b
    end

    def write_raster_lines(buf, bitmap)
      header = [0x47, BYTES_PER_LINE].pack("Cv")
      bitmap.width.times do |x|
        buf << header
        buf << encode_column(bitmap, x)
      end
    end

    def encode_column(bitmap, x)
      line = Array.new(BYTES_PER_LINE, 0)
      offset = @tape.right_margin_pins
      bitmap.height.times do |y|
        next unless bitmap.black?(x, y)

        pin = offset + y
        line[pin / 8] |= 1 << (7 - (pin % 8))
      end
      line.pack("C*")
    end
  end
end
