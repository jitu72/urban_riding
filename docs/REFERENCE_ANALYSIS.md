# Reference Analysis

## Scope and separation

OpenLiberty was inspected as a technical reference outside the Godot project at
`/home/jitu/Documents/reference_projects/OpenLiberty`, commit
`b2fcfd2b4c7cdd8d72f066178b9310c8e3c8a5a0`. No source code, game data, models,
textures, audio, or other assets from that checkout were copied into
**urban_riding**. The project remains an original implementation.

## Findings

- The reference is an open-source C++ driving project, not a drop-in Godot
  implementation. Its map-data loader expects external game data; this is not
  suitable as a self-contained offline content dependency for this prototype.
- Its vehicle scripts document unfinished reverse/braking behavior. They were
  useful as a reminder to test direction changes and braking independently,
  not as implementation material.
- The reference repository identifies its license as MIT. No third-party
  component has been incorporated into this project, so no reference license
  copy is required for the current implementation.

Future reuse of any reference code or assets would require a new, item-specific
license and provenance review, plus updating this document and any required
notices before integration.
