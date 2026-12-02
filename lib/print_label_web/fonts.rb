# frozen_string_literal: true

module PrintLabelWeb
  FontChoice = Data.define(:id, :name, :pango_family, :sample) do
    def pango_desc(size_pt)
      "#{pango_family} #{size_pt}"
    end

    def to_h
      {id: id, name: name, sample: sample}
    end
  end

  module Fonts
    ALL = [
      FontChoice.new(
        id: "sans",
        name: "Clean Sans",
        pango_family: "Helvetica Neue, Inter, Liberation Sans, DejaVu Sans, sans-serif",
        sample: "Kitchen Spices"
      ),
      FontChoice.new(
        id: "sans_bold",
        name: "Bold Sans",
        pango_family: "Helvetica Neue, Inter, Liberation Sans, DejaVu Sans, sans-serif Bold",
        sample: "FRAGILE"
      ),
      FontChoice.new(
        id: "rounded",
        name: "Soft Rounded",
        pango_family: "Arial Rounded MT Bold, SF Pro Rounded, Quicksand, DejaVu Sans, sans-serif",
        sample: "Lunch Box"
      ),
      FontChoice.new(
        id: "serif",
        name: "Classic Serif",
        pango_family: "Georgia, Liberation Serif, DejaVu Serif, serif",
        sample: "Earl Grey Tea"
      ),
      FontChoice.new(
        id: "mono",
        name: "Typewriter Mono",
        pango_family: "Menlo, JetBrains Mono, Liberation Mono, DejaVu Sans Mono, monospace",
        sample: "USB-C 100W"
      ),
      FontChoice.new(
        id: "jp_sans",
        name: "Japanese Sans (日本語)",
        pango_family: "Hiragino Sans, Noto Sans CJK JP, sans-serif",
        sample: "しょうゆ・みりん"
      )
    ].freeze

    BY_ID = ALL.each_with_object({}) { |font, map| map[font.id] = font }.freeze

    def self.find(id)
      return ALL.first if id.nil? || id.to_s.strip.empty?

      BY_ID[id.to_s] || raise(ArgumentError, "Unknown font: #{id}")
    end
  end
end
