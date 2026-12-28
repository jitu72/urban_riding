#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
godot_bin="${GODOT_BIN:-godot}"

if ! command -v "$godot_bin" >/dev/null 2>&1; then
	printf 'Godot executable not found: %s\n' "$godot_bin" >&2
	exit 127
fi

tests=(
	overhaul_state_regression_test.gd
	multimap_integration_test.gd
	save_recovery_test.gd
	vehicle_regression_test.gd
	road_ramp_stability_test.gd
	driving_smoke_test.gd
	world_vegetation_test.gd
	tree_collision_test.gd
)

for test_script in "${tests[@]}"; do
	printf '\n==> %s\n' "$test_script"
	"$godot_bin" --headless --path "$project_root" --script "res://tests/$test_script"
done

printf '\nAll urban_riding regression tests passed.\n'
