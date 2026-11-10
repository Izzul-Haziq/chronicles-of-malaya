shader_type canvas_item;

// Required in Godot 4 to read the pixels behind the ColorRect
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

// Controls the progress of the shine expansion (0.0 = normal, 1.0 = solid white)
uniform float shine_progress : hint_range(0.0, 1.0) = 0.0;
// Controls the final fade out opacity after the whiteout (0.0 to 1.0)
uniform float fade_opacity : hint_range(0.0, 1.0) = 1.0;
// How sharp or soft the edge of the shine circle is
uniform float smoothness : hint_range(0.0, 1.0) = 0.2;

void fragment() {
    // Read the current screen texture using the Godot 4 syntax
    vec4 screen_color = texture(screen_texture, SCREEN_UV);
    
    // Calculate distance from the center of the screen
    vec2 center = vec2(0.5, 0.5);
    float dist = distance(UV, center);
    
    // Maps the expansion radius so it pushes past the screen corners
    float max_radius = 0.75; 
    float current_radius = shine_progress * max_radius;
    
    // Create a smooth circular mask growing from the center
    float shine_mask = smoothstep(current_radius, current_radius - smoothness, dist);
    
    // Mix between the normal screen colors and pure white based on the mask
    vec4 mix_white = mix(screen_color, vec4(1.0, 1.0, 1.0, 1.0), shine_mask);
    
    // Apply the final overall opacity fade out step
    COLOR = mix(screen_color, mix_white, fade_opacity);
}
