# frozen_string_literal: true

require_relative "test_helper"

class RenderingTest < Minitest::Test
  def test_text_renderer_produces_exact_tape_height_and_valid_png
    tape = PrintLabelWeb::Tapes.find(12)
    bitmap = PrintLabelWeb::TextRenderer.render("Olive Oil & Salt <1>", tape: tape, font: PrintLabelWeb::Fonts.find("sans"))

    assert_equal 150, bitmap.height
    assert_operator bitmap.width, :>, 50
    assert_operator bitmap.length_mm, :>, 3.0

    # Must contain only pure 0 or 255 pixels
    unique = bitmap.pixels.bytes.uniq.sort
    assert_equal [0, 255], unique

    png = bitmap.to_png
    assert_equal "\x89PNG".b, png.byteslice(0, 4)
  end

  def test_text_renderer_supports_japanese_font
    tape = PrintLabelWeb::Tapes.find(18)
    bitmap = PrintLabelWeb::TextRenderer.render("しょうゆ", tape: tape, font: PrintLabelWeb::Fonts.find("jp_sans"))

    assert_equal 234, bitmap.height
    assert_includes bitmap.pixels.bytes, 0
  end

  def test_image_processor_resizes_and_dithers_png
    tape = PrintLabelWeb::Tapes.find(12)
    # Create a 100x80 gradient PNG in memory
    grad = Vips::Image.grey(100, 80, uchar: true)
    png_bytes = grad.write_to_buffer(".png")

    %w[atkinson floyd_steinberg threshold].each do |mode|
      bitmap = PrintLabelWeb::ImageProcessor.process(png_bytes, tape: tape, dither: mode, threshold: 128, invert: false)
      assert_equal 150, bitmap.height
      assert_operator bitmap.width, :>, 100
      assert_equal [0, 255], bitmap.pixels.bytes.uniq.sort
    end
  end

  def test_image_processor_rejects_corrupt_bytes
    tape = PrintLabelWeb::Tapes.find(12)
    assert_raises(ArgumentError) do
      PrintLabelWeb::ImageProcessor.process("not an image", tape: tape)
    end
  end
end
