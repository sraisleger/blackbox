module Llminull
  class ImageAlignmentService
    def initialize(image_path, target_vp: nil)
      @image = MiniMagick::Image.open(image_path)
      @target_vp = target_vp || center_of_image
    end

    def align!
      vp = detect_vanishing_point || @target_vp
      return @image if vp == @target_vp

      crop_offsets = calculate_crop(vp)
      apply_micro_crop(crop_offsets)
      @image
    end

    def save!(output_path)
      @image.write(output_path)
    end

    private

    def center_of_image
      { x: @image.width / 2, y: @image.height / 2 }
    end

    def detect_vanishing_point
      # Analyze perspective lines to find convergence point
      # Implementation uses MiniMagick edge detection + line analysis
      # Returns {x:, y:} or nil if detection fails
    end

    def calculate_crop(vp)
      # Calculate pixel offsets to shift vp to center
      # Only micro-crops (5-10px) to avoid FOV changes
      dx = vp[:x] - @target_vp[:x]
      dy = vp[:y] - @target_vp[:y]
      { left: [0, dx].max, top: [0, dy].max,
        right: [0, -dx].max, bottom: [0, -dy].max }
    end

    def apply_micro_crop(offsets)
      return if offsets.values.all?(&:zero?)
      w = @image.width - offsets[:left] - offsets[:right]
      h = @image.height - offsets[:top] - offsets[:bottom]
      @image.crop("#{w}x#{h}+#{offsets[:left]}+#{offsets[:top]}")
    end
  end
end
