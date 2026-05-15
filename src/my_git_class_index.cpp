#include "my_git_class.h"
#include <git2.h>
#include <string>

using namespace godot;

/**
 * @brief 指定したファイルをインデックスに追加します。
 * @param p_repo_path リポジトリのパス
 * @param p_file_path 追加するファイルのパス（リポジトリルートからの相対パス）
 * @param p_update true の場合、追跡されている全ファイルの変更をインデックスに追加します（--update 相当）。
 * @return 成功時は "success"、失敗時はエラーメッセージ
 */
String MyGitClass::add(const String &p_repo_path, const String &p_file_path, bool p_update) {
    git_libgit2_init();
    git_repository *repo = nullptr;
    std::string repo_path = p_repo_path.utf8().get_data();
    int error = git_repository_open(&repo, repo_path.c_str());
    if (error < 0) {
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    git_index *index = nullptr;
    error = git_repository_index(&index, repo);
    if (error < 0) {
        git_repository_free(repo);
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    if (p_update) {
        error = git_index_update_all(index, nullptr, nullptr, nullptr);
    } else {
        std::string file_path = p_file_path.utf8().get_data();
        error = git_index_add_bypath(index, file_path.c_str());
    }

    if (error < 0) {
        git_index_free(index);
        git_repository_free(repo);
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    error = git_index_write(index);
    git_index_free(index);
    git_repository_free(repo);
    git_libgit2_shutdown();

    return get_git_error(error);
}

/**
 * @brief 指定したファイルをHEADの状態に復元します。
 * @param p_repo_path リポジトリのパス
 * @param p_file_path 復元するファイルのパス（リポジトリルートからの相対パス）
 * @return 成功時は "success"、失敗時はエラーメッセージ
 */
String MyGitClass::restore(const String &p_repo_path, const String &p_file_path) {
    git_libgit2_init();
    git_repository *repo = nullptr;
    std::string repo_path = p_repo_path.utf8().get_data();
    int error = git_repository_open(&repo, repo_path.c_str());
    if (error < 0) {
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    std::string file_path = p_file_path.utf8().get_data();
    char *paths[1] = {const_cast<char *>(file_path.c_str())};
    git_strarray pathspec = {paths, 1};

    git_checkout_options checkout_opts = GIT_CHECKOUT_OPTIONS_INIT;
    checkout_opts.checkout_strategy = GIT_CHECKOUT_FORCE;
    checkout_opts.paths = pathspec;

    git_object *head_obj = nullptr;
    error = git_revparse_single(&head_obj, repo, "HEAD");
    if (error < 0) {
        git_repository_free(repo);
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    error = git_checkout_tree(repo, head_obj, &checkout_opts);

    git_object_free(head_obj);
    git_repository_free(repo);
    git_libgit2_shutdown();

    return get_git_error(error);
}
