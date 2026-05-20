#include "my_git_class.h"
#include <git2.h>
#include <string>

using namespace godot;

/**
 * @brief リポジトリの状態を取得します。
 * @param p_path リポジトリのパス
 * @return クリーンな状態の場合 "clean"、作業中の場合 "in-progress"、失敗時はエラーメッセージ
 */
String MyGitClass::get_repo_state(const String &p_path) {
    int error = git_libgit2_init();
    if (error < 0) {
        git_libgit2_shutdown();
        return "libgit2 init:" + get_git_error(error);
    }
    git_repository *repo = nullptr;
    std::string path = p_path.utf8().get_data();
    error = git_repository_open(&repo, path.c_str());
    if (error < 0) {
        git_libgit2_shutdown();
        return "open:" + get_git_error(error);
    }
    git_repository_state_t state = (git_repository_state_t)git_repository_state(repo);
    git_repository_free(repo);
    git_libgit2_shutdown();
    return state == GIT_REPOSITORY_STATE_NONE ? "clean" : "in-progress";
}

/**
 * @brief 指定パスに新規Gitリポジトリを初期化します。
 * @param p_path リポジトリを作成するディレクトリのパス
 * @return 成功時は "success"、失敗時はエラーメッセージ
 */
String MyGitClass::init_repository(const String &p_path) {
    int error = git_libgit2_init();
    if (error < 0) {
        git_libgit2_shutdown();
        return "libgit2 init:" + get_git_error(error);
    }
    git_repository *repo = nullptr;
    std::string path = p_path.utf8().get_data();
    error = git_repository_init(&repo, path.c_str(), 0);
    if (error < 0) {
        git_libgit2_shutdown();
        return "repo init:" + get_git_error(error);
    }
    git_repository_free(repo);
    git_libgit2_shutdown();
    return "success";
}
