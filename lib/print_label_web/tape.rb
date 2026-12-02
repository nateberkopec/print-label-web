# frozen_string_literal: true

module PrintLabelWeb
  Tape = Data.define(:width, :printable_pixels, :right_margin_pins, :media_byte) do
    def label
      formatted = (width == width.to_i) ? width.to_i.to_s : width.to_s
      "#{formatted}mm"
    end

    def to_h
      {
        width: width,
        label: label,
        printable_pixels: printable_pixels
      }
    end
  end

  module Tapes
    ALL = [
      Tape.new(width: 3.5, printable_pixels: 48, right_margin_pins: 264, media_byte: 0x04),
      Tape.new(width: 6.0, printable_pixels: 64, right_margin_pins: 256, media_byte: 0x06),
      Tape.new(width: 9.0, printable_pixels: 106, right_margin_pins: 235, media_byte: 0x09),
      Tape.new(width: 12.0, printable_pixels: 150, right_margin_pins: 213, media_byte: 0x0c),
      Tape.new(width: 18.0, printable_pixels: 234, right_margin_pins: 171, media_byte: 0x12),
      Tape.new(width: 24.0, printable_pixels: 320, right_margin_pins: 128, media_byte: 0x18),
      Tape.new(width: 36.0, printable_pixels: 454, right_margin_pins: 61, media_byte: 0x24)
    ].freeze

    BY_WIDTH = ALL.each_with_object({}) { |tape, map| map[tape.width] = tape }.freeze

    def self.find(raw_width)
      width = Float(raw_width)
      BY_WIDTH[width] || raise(ArgumentError, "Unsupported tape width: #{raw_width}mm")
    rescue ArgumentError, TypeError
      raise ArgumentError, "Unsupported tape width: #{raw_width}"
    end
  end
end
