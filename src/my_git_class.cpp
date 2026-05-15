#include "my_git_class.h"
#include <git2.h>
#include <godot_cpp/core/class_db.hpp>
#include <string>

using namespace godot;

void MyGitClass::_bind_methods() {
    ClassDB::bind_method(D_METHOD("get_repo_state", "path"), &MyGitClass::get_repo_state);
}

String MyGitClass::get_repo_state(const String &p_path) {
    git_libgit2_init();
    git_repository *repo = nullptr;
    std::string path = p_path.utf8().get_data();
    int error = git_repository_open(&repo, path.c_str());
    if (error < 0) {
        git_libgit2_shutdown();
        return "error: could not open repo";
    }
    git_repository_state_t state = (git_repository_state_t)git_repository_state(repo);
    git_repository_free(repo);
    git_libgit2_shutdown();
    return state == GIT_REPOSITORY_STATE_NONE ? "clean" : "in-progress";
}