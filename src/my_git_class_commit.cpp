#include "my_git_class.h"
#include <git2.h>
#include <string>

using namespace godot;

/**
 * @brief ステージングされた変更をコミットします。
 * @param p_repo_path リポジトリのパス
 * @param p_message コミットメッセージ
 * @param p_author_name 作者名
 * @param p_author_email 作者のメールアドレス
 * @return 成功時は "success"、失敗時はエラーメッセージ
 */
String MyGitClass::commit(const String &p_repo_path, const String &p_message, const String &p_author_name, const String &p_author_email) {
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

    git_oid tree_id;
    error = git_index_write_tree(&tree_id, index);
    if (error < 0) {
        git_index_free(index);
        git_repository_free(repo);
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    git_tree *tree = nullptr;
    error = git_tree_lookup(&tree, repo, &tree_id);
    if (error < 0) {
        git_index_free(index);
        git_repository_free(repo);
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    git_signature *sig = nullptr;
    std::string author_name = p_author_name.utf8().get_data();
    std::string author_email = p_author_email.utf8().get_data();
    error = git_signature_now(&sig, author_name.c_str(), author_email.c_str());
    if (error < 0) {
        git_tree_free(tree);
        git_index_free(index);
        git_repository_free(repo);
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    git_commit *parent_commit = nullptr;
    int parent_count = 0;
    const git_commit *parents[1] = {nullptr};
    git_oid parent_id;
    int head_error = git_reference_name_to_id(&parent_id, repo, "HEAD");
    if (head_error == 0) {
        error = git_commit_lookup(&parent_commit, repo, &parent_id);
        if (error < 0) {
            git_signature_free(sig);
            git_tree_free(tree);
            git_index_free(index);
            git_repository_free(repo);
            git_libgit2_shutdown();
            return get_git_error(error);
        }
        parents[0] = parent_commit;
        parent_count = 1;
    }

    git_oid commit_id;
    std::string message = p_message.utf8().get_data();
    error = git_commit_create(
        &commit_id,
        repo,
        "HEAD",
        sig,
        sig,
        nullptr,
        message.c_str(),
        tree,
        parent_count,
        parents
    );

    if (parent_commit != nullptr) {
        git_commit_free(parent_commit);
    }
    git_signature_free(sig);
    git_tree_free(tree);
    git_index_free(index);
    git_repository_free(repo);
    git_libgit2_shutdown();

    return get_git_error(error);
}

/**
 * @brief ファイルを追加してそのままコミットします。
 * @param p_repo_path リポジトリのパス
 * @param p_file_path 追加するファイルのパス（update が true の場合は無視されます）
 * @param p_message コミットメッセージ
 * @param p_author_name 作者名
 * @param p_author_email 作者のメールアドレス
 * @param p_update true の場合、追跡されている全ファイルの変更を追加してからコミットします。
 * @return 成功時は "success"、失敗時はエラーメッセージ
 */
String MyGitClass::add_and_commit(const String &p_repo_path, const String &p_file_path, const String &p_message, const String &p_author_name, const String &p_author_email, bool p_update) {
    String result = add(p_repo_path, p_file_path, p_update);
    if (result != "success") {
        return result;
    }
    return commit(p_repo_path, p_message, p_author_name, p_author_email);
}
