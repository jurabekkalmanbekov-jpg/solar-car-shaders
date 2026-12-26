# Solar Car Shaders

Car materials for Godot 4: paint with flakes, lamps with depth, tinted glass, grilles, interior trim and wet asphalt. Seven shaders, 20 ready-made materials, no textures.

![Blue metallic car on wet asphalt](docs/rain.jpg)

| Color-shift paint | Stripes |
| --- | --- |
| ![Color-shift paint](docs/color_shift.jpg) | ![White paint with blue stripes](docs/stripes.jpg) |
| **Projector lamps and hex grille** | **Lamps and interior finishes** |
| ![Headlamp close-up](docs/headlamp.jpg) | ![Three lamps on flat quads and six interior finishes](docs/samples.jpg) |

## Install

1. Copy `addons/solar_car_shaders` into the `addons` folder of your project.
2. Drag a material from `addons/solar_car_shaders/materials` onto a mesh.

There is no plugin to enable. To change a material, right-click it in the inspector and choose **Make Unique** first, so that the original file stays as it is.

## Shaders

| Shader | What it does | Needs UVs |
| --- | --- | --- |
| `car_paint` | Metallic base, flakes, clear coat, color shift, twin stripes, rain beads | No |
| `lamp` | Up to four lamps behind flat glass, with chrome bowls, projector lenses or bulbs, halo rings and a light guide | No |
| `lamp_flare` | Glare visible only from inside the beam | No |
| `car_glass` | Tinted glass that reflects more at grazing angles, rain beads, heater wires | Heater wires only |
| `hex_grille` | Honeycomb grille on a flat surface | No |
| `interior_trim` | Leather, perforated leather, fabric, carbon fiber, brushed metal, walnut | Perforated leather only |
| `wet_asphalt` | Asphalt with wetness, puddles and raindrop ripples; accepts your own textures | No |

Patterns are measured in meters in the mesh's local space (world space for asphalt). A car modeled at another scale needs its transform applied, or different density values.

## Usage

Duplicate a material before you change it from code:

```gdscript
var paint: ShaderMaterial = load("res://addons/solar_car_shaders/materials/paint_red.tres").duplicate()
paint.set_shader_parameter("base_color", Color(0.02, 0.3, 0.12))
paint.set_shader_parameter("rain_beads", 1.0)
$Body.material_override = paint
```

### Lamps

On a `QuadMesh`, `lamp` works as is: it draws one lamp of the given `radius` in the middle.

For the lamp glass of a car, list the lamps in the mesh's local space. `xyz` is the center and `w` the radius:

```gdscript
var lamp: ShaderMaterial = load("res://addons/solar_car_shaders/materials/headlamp_projector.tres").duplicate()
lamp.set_shader_parameter("faces_negative_z", true)  # The car's nose points to -Z.
lamp.set_shader_parameter("mirror_x", true)          # Repeat on the other side.
lamp.set_shader_parameter("lamp_count", 2)
lamp.set_shader_parameter("lamps", PackedVector4Array([
	Vector4(0.71, 0.46, -2.36, 0.033),
	Vector4(0.61, 0.44, -2.40, 0.033),
	Vector4(), Vector4(),
]))
```

`power` controls the lamps, `running_power` the halo ring and the light guide. The shader makes the lamp glow but does not light the scene. Add a `SpotLight3D` for that.

### Lamp flare

Put a `QuadMesh` of 2 × 2 m at the lamp, with the node's -Z axis along the beam, and use `lamp_flare.tres`. Set `extra_cull_margin` to about 4, because the quad turns to the camera in the shader.

### Rain

Fade these from 0 to 1 together:

- `wet_asphalt`: `wetness` and `rain_ripples`
- `car_paint` and `car_glass`: `rain_beads`

Reflections of the car in puddles need screen-space reflections in the environment.

## Limits

- `lamp` and `hex_grille` expect flat or nearly flat surfaces.
- `lamp` and `lamp_flare` expect uniform scale.
- `wet_asphalt` is mapped from above, so it stretches on steep slopes.
- Paint, glass and chrome need something to reflect. Use a sky with bright areas or a `ReflectionProbe`.

## Compatibility

Rendered on Godot 4.5.1, Windows, NVIDIA, with the Forward+, Mobile and Compatibility renderers. Colors look slightly different in Compatibility, and screen-space reflections exist only in Forward+. Other Godot versions and graphics cards have not been tested.

## Demo

Clone the repository, open it as a Godot project and run it. The ZIP download contains only the add-on, without the demo.

```sh
git clone https://github.com/jurabekkalmanbekov-jpg/solar-car-shaders.git
```

| Input | Action |
| --- | --- |
| 1–5 | Paint |
| R | Rain |
| L | Lights |
| Tab | Next view |
| Drag, wheel | Orbit, zoom |

## License

[MIT](LICENSE), including the demo car, the Solar Nova R. The shaders were first made for the racing game Solar Rush.
