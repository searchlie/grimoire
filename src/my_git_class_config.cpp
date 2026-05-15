#include "my_git_class.h"
#include <git2.h>
#include <string>

using namespace godot;

/**
 * @brief リポジトリの設定にキーと値を設定します。
 * @param p_repo_path リポジトリのパス
 * @param p_key 設定キー（例: "user.name"）
 * @param p_value 設定値
 * @return 成功時は "success"、失敗時はエラーメッセージ
 */
String MyGitClass::set_config(const String &p_repo_path, const String &p_key, const String &p_value) {
    git_libgit2_init();
    git_repository *repo = nullptr;
    std::string repo_path = p_repo_path.utf8().get_data();
    int error = git_repository_open(&repo, repo_path.c_str());
    if (error < 0) {
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    git_config *config = nullptr;
    error = git_repository_config(&config, repo);
    if (error < 0) {
        git_repository_free(repo);
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    std::string key = p_key.utf8().get_data();
    std::string value = p_value.utf8().get_data();

    error = git_config_set_string(config, key.c_str(), value.c_str());

    git_config_free(config);
    git_repository_free(repo);
    git_libgit2_shutdown();

    return get_git_error(error);
}
