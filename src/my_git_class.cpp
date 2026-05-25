#include "my_git_class.h"
#include <git2.h>
#include <godot_cpp/core/class_db.hpp>
#include <string>

using namespace godot;

/**
 * @brief libgit2 のエラーコードを文字列に変換します。
 * @param p_error libgit2 の戻り値
 * @return 成功時は "success"、失敗時はエラーメッセージ
 */
String MyGitClass::get_git_error(int p_error) {
    if (p_error >= 0) {
        return "success";
    }
    const git_error *e = git_error_last();
    if (e != nullptr && e->message != nullptr) {
        return String("error: ") + String::utf8(e->message);
    }
    return "error: unknown";
}

void MyGitClass::_bind_methods() {
    ClassDB::bind_method(D_METHOD("get_repo_state", "path"), &MyGitClass::get_repo_state);
    ClassDB::bind_method(D_METHOD("add", "repo_path", "file_path", "update"), &MyGitClass::add, DEFVAL(false));
    ClassDB::bind_method(D_METHOD("commit", "repo_path", "message", "author_name", "author_email"), &MyGitClass::commit);
    ClassDB::bind_method(D_METHOD("add_and_commit", "repo_path", "file_path", "message", "author_name", "author_email", "update"), &MyGitClass::add_and_commit, DEFVAL(false));
    ClassDB::bind_method(D_METHOD("switch_branch", "repo_path", "branch_name", "create"), &MyGitClass::switch_branch, DEFVAL(false));
    ClassDB::bind_method(D_METHOD("restore", "repo_path", "file_path"), &MyGitClass::restore);
    ClassDB::bind_method(D_METHOD("merge", "repo_path", "branch_name"), &MyGitClass::merge);
    ClassDB::bind_method(D_METHOD("init_repository", "path"), &MyGitClass::init_repository);
    ClassDB::bind_method(D_METHOD("set_config", "repo_path", "key", "value"), &MyGitClass::set_config);
    ClassDB::bind_method(D_METHOD("get_commit_log", "repo_path", "max_count"), &MyGitClass::get_commit_log, DEFVAL(0));
    ClassDB::bind_method(D_METHOD("checkout_commit", "repo_path", "commit_hash"), &MyGitClass::checkout_commit);
    ClassDB::bind_method(D_METHOD("get_local_branches", "repo_path"), &MyGitClass::get_local_branches);
}
