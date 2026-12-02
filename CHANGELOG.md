# Changelog

## [Unreleased]

- Private library revision 18 resolves Gamepad and custom layouts on clients
  with a third preset. Renaming the active custom layout delivers its new name
  to layout callbacks. Existing Modern, Classic, and custom saved keys are
  preserved on clients with two presets.
- Addons sharing the fork can load in either order and retain their registered
  position callbacks and settings controls.
