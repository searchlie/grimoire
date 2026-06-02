#include "my_git_class.h"
#include <git2.h>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <string>

using namespace godot;

/**
 * @brief リポジトリのコミット履歴を取得します。
 * @param p_repo_path リポジトリのパス
 * @param p_max_count 取得する最大コミット数（0以下の場合は制限なし）
 * @return Array[Dictionary]。各Dictionaryは hash, message, time(int), parents(PackedStringArray) を含む。失敗時は空のArray。
 */
Array MyGitClass::get_commit_log(const String &p_repo_path, int p_max_count) {
    Array result;
    git_libgit2_init();
    git_repository *repo = nullptr;
    std::string repo_path = p_repo_path.utf8().get_data();
    int error = git_repository_open(&repo, repo_path.c_str());
    if (error < 0) {
        git_libgit2_shutdown();
        return result;
    }

    git_revwalk *walker = nullptr;
    error = git_revwalk_new(&walker, repo);
    if (error < 0) {
        git_repository_free(repo);
        git_libgit2_shutdown();
        return result;
    }

    git_revwalk_sorting(walker, GIT_SORT_TOPOLOGICAL | GIT_SORT_TIME);
    error = git_revwalk_push_glob(walker, "refs/heads/*");
    if (error < 0) {
        git_revwalk_free(walker);
        git_repository_free(repo);
        git_libgit2_shutdown();
        return result;
    }

    git_oid oid;
    int count = 0;
    while (git_revwalk_next(&oid, walker) == 0) {
        if (p_max_count > 0 && count >= p_max_count) {
            break;
        }

        git_commit *commit = nullptr;
        error = git_commit_lookup(&commit, repo, &oid);
        if (error < 0) {
            continue;
        }

        Dictionary dict;

        char oid_str[GIT_OID_SHA1_HEXSIZE + 1];
        git_oid_tostr(oid_str, sizeof(oid_str), &oid);
        dict["hash"] = String(oid_str);

        const char *msg = git_commit_message(commit);
        if (msg != nullptr) {
            dict["message"] = String::utf8(msg);
        } else {
            dict["message"] = "";
        }

        git_time_t time = git_commit_time(commit);
        dict["time"] = static_cast<int64_t>(time);

        PackedStringArray parents;
        unsigned int parent_count = git_commit_parentcount(commit);
        for (unsigned int i = 0; i < parent_count; ++i) {
            const git_oid *parent_oid = git_commit_parent_id(commit, i);
            if (parent_oid != nullptr) {
                char parent_oid_str[GIT_OID_SHA1_HEXSIZE + 1];
                git_oid_tostr(parent_oid_str, sizeof(parent_oid_str), parent_oid);
                parents.push_back(String(parent_oid_str));
            }
        }
        dict["parents"] = parents;

        result.push_back(dict);
        git_commit_free(commit);
        count++;
    }

    git_revwalk_free(walker);
    git_repository_free(repo);
    git_libgit2_shutdown();

    return result;
}

/**
 * @brief 指定したコミットにチェックアウトします（HEADを移動）。
 * @param p_repo_path リポジトリのパス
 * @param p_commit_hash チェックアウトするコミットのハッシュ（OID文字列）
 * @return 成功時は "success"、失敗時はエラーメッセージ
 */
String MyGitClass::checkout_commit(const String &p_repo_path, const String &p_commit_hash) {
    git_libgit2_init();
    git_repository *repo = nullptr;
    std::string repo_path = p_repo_path.utf8().get_data();
    int error = git_repository_open(&repo, repo_path.c_str());
    if (error < 0) {
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    std::string commit_hash = p_commit_hash.utf8().get_data();
    git_object *target = nullptr;
    error = git_revparse_single(&target, repo, commit_hash.c_str());
    if (error < 0) {
        git_repository_free(repo);
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    git_checkout_options checkout_opts = GIT_CHECKOUT_OPTIONS_INIT;
    checkout_opts.checkout_strategy = GIT_CHECKOUT_SAFE;
    error = git_checkout_tree(repo, target, &checkout_opts);
    if (error < 0) {
        git_object_free(target);
        git_repository_free(repo);
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    const git_oid *target_oid = git_object_id(target);
    error = git_repository_set_head_detached(repo, target_oid);

    git_object_free(target);
    git_repository_free(repo);
    git_libgit2_shutdown();

    return get_git_error(error);
}
