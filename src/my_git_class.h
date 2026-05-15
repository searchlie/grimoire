#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/string.hpp>

class MyGitClass : public godot::RefCounted {
    GDCLASS(MyGitClass, godot::RefCounted)
protected:
    static void _bind_methods();
public:
    godot::String get_repo_state(const godot::String &p_path);
};