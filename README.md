# Chinese Life update

Replace files at matching paths in your existing project. Close Godot first and back up your project.

- scripts/: all 7 scripts
- data/: all 4 JSON files (original content preserved; vocabulary missing IDs added)
- scenes/player/: player scene and generated SpriteFrames resource

Set ContentDB, Vocabulary, DialogueManager autoloads in that order if not already present. Set main scene if needed. NPC and main scenes are intentionally not replaced so your instance edits remain.

Sprite sheet: 48x48 cells, rows 6/8/9/10 idle, 11/13/14/15 walk, 16/18/19/20 run; four columns. Run animation uses its own frames. Godot was not available to run the project.

Vocabulary translations added where known; remaining blank meanings require review.
