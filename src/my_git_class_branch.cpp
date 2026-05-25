#include "my_git_class.h"
#include <git2.h>
#include <string>

using namespace godot;

/**
 * @brief 指定したブランチに切り替えます。
 * @param p_repo_path リポジトリのパス
 * @param p_branch_name 切り替え先のブランチ名
 * @param p_create true の場合、ブランチが存在しなければ作成してから切り替えます。
 * @return 成功時は "success"、失敗時はエラーメッセージ
 */
String MyGitClass::switch_branch(const String &p_repo_path, const String &p_branch_name, bool p_create) {
    git_libgit2_init();
    git_repository *repo = nullptr;
    std::string repo_path = p_repo_path.utf8().get_data();
    int error = git_repository_open(&repo, repo_path.c_str());
    if (error < 0) {
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    std::string branch_name = p_branch_name.utf8().get_data();
    git_reference *branch_ref = nullptr;
    error = git_branch_lookup(&branch_ref, repo, branch_name.c_str(), GIT_BRANCH_LOCAL);

    if (error < 0 && p_create) {
        git_oid head_oid;
        error = git_reference_name_to_id(&head_oid, repo, "HEAD");
        if (error < 0) {
            git_repository_free(repo);
            git_libgit2_shutdown();
            return get_git_error(error);
        }

        git_commit *commit = nullptr;
        error = git_commit_lookup(&commit, repo, &head_oid);
        if (error < 0) {
            git_repository_free(repo);
            git_libgit2_shutdown();
            return get_git_error(error);
        }

        git_reference *new_ref = nullptr;
        error = git_branch_create(&new_ref, repo, branch_name.c_str(), commit, 0);
        git_commit_free(commit);
        if (error < 0) {
            git_repository_free(repo);
            git_libgit2_shutdown();
            return get_git_error(error);
        }
        branch_ref = new_ref;
    } else if (error < 0) {
        git_repository_free(repo);
        git_libgit2_shutdown();
        return get_git_error(error);
    } else if (p_create) {
        git_reference_free(branch_ref);
        git_repository_free(repo);
        git_libgit2_shutdown();
        return "error: branch already exists";
    }

    const char *ref_name = git_reference_name(branch_ref);

    git_object *treeish = nullptr;
    error = git_revparse_single(&treeish, repo, ref_name);
    if (error < 0) {
        git_reference_free(branch_ref);
        git_repository_free(repo);
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    git_checkout_options checkout_opts = GIT_CHECKOUT_OPTIONS_INIT;
    checkout_opts.checkout_strategy = GIT_CHECKOUT_SAFE;
    error = git_checkout_tree(repo, treeish, &checkout_opts);
    if (error < 0) {
        git_object_free(treeish);
        git_reference_free(branch_ref);
        git_repository_free(repo);
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    error = git_repository_set_head(repo, ref_name);

    git_object_free(treeish);
    git_reference_free(branch_ref);
    git_repository_free(repo);
    git_libgit2_shutdown();

    return get_git_error(error);
}

/**
 * @brief 指定したブランチを現在のブランチにマージします。
 * @param p_repo_path リポジトリのパス
 * @param p_branch_name マージするブランチ名
 * @return 成功時は "success"、失敗時はエラーメッセージ
 */
String MyGitClass::merge(const String &p_repo_path, const String &p_branch_name) {
    git_libgit2_init();
    git_repository *repo = nullptr;
    std::string repo_path = p_repo_path.utf8().get_data();
    int error = git_repository_open(&repo, repo_path.c_str());
    if (error < 0) {
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    std::string branch_name = p_branch_name.utf8().get_data();
    std::string ref_name = "refs/heads/" + branch_name;

    git_annotated_commit *annotated = nullptr;
    error = git_annotated_commit_from_revspec(&annotated, repo, ref_name.c_str());
    if (error < 0) {
        git_repository_free(repo);
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    git_merge_analysis_t analysis;
    git_merge_preference_t preference;
    error = git_merge_analysis(&analysis, &preference, repo, (const git_annotated_commit **)&annotated, 1);
    if (error < 0) {
        git_annotated_commit_free(annotated);
        git_repository_free(repo);
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    if (analysis & GIT_MERGE_ANALYSIS_UP_TO_DATE) {
        git_annotated_commit_free(annotated);
        git_repository_free(repo);
        git_libgit2_shutdown();
        return "success";
    }

    if (analysis & GIT_MERGE_ANALYSIS_FASTFORWARD) {
        git_reference *target_ref = nullptr;
        error = git_repository_head(&target_ref, repo);
        if (error < 0) {
            git_annotated_commit_free(annotated);
            git_repository_free(repo);
            git_libgit2_shutdown();
            return get_git_error(error);
        }

        const git_oid *target_oid = git_annotated_commit_id(annotated);

        git_reference *new_ref = nullptr;
        error = git_reference_set_target(&new_ref, target_ref, target_oid, "merge: Fast-forward");
        git_reference_free(target_ref);
        if (error < 0) {
            git_annotated_commit_free(annotated);
            git_repository_free(repo);
            git_libgit2_shutdown();
            return get_git_error(error);
        }
        git_reference_free(new_ref);

        git_checkout_options checkout_opts = GIT_CHECKOUT_OPTIONS_INIT;
        checkout_opts.checkout_strategy = GIT_CHECKOUT_SAFE;
        error = git_checkout_head(repo, &checkout_opts);

        git_annotated_commit_free(annotated);
        git_repository_free(repo);
        git_libgit2_shutdown();
        return get_git_error(error);
    }

    if (analysis & GIT_MERGE_ANALYSIS_NORMAL) {
        git_merge_options merge_opts = GIT_MERGE_OPTIONS_INIT;
        git_checkout_options checkout_opts = GIT_CHECKOUT_OPTIONS_INIT;
        checkout_opts.checkout_strategy = GIT_CHECKOUT_SAFE;

        error = git_merge(repo, (const git_annotated_commit **)&annotated, 1, &merge_opts, &checkout_opts);
        if (error < 0) {
            git_annotated_commit_free(annotated);
            git_repository_free(repo);
            git_libgit2_shutdown();
            return get_git_error(error);
        }

        git_index *index = nullptr;
        error = git_repository_index(&index, repo);
        if (error < 0) {
            git_annotated_commit_free(annotated);
            git_repository_free(repo);
            git_libgit2_shutdown();
            return get_git_error(error);
        }

        if (git_index_has_conflicts(index)) {
            git_index_free(index);
            git_annotated_commit_free(annotated);
            git_repository_free(repo);
            git_libgit2_shutdown();
            return "error: merge conflicts detected";
        }

        git_oid tree_id;
        error = git_index_write_tree(&tree_id, index);
        if (error < 0) {
            git_index_free(index);
            git_annotated_commit_free(annotated);
            git_repository_free(repo);
            git_libgit2_shutdown();
            return get_git_error(error);
        }

        git_tree *tree = nullptr;
        error = git_tree_lookup(&tree, repo, &tree_id);
        if (error < 0) {
            git_index_free(index);
            git_annotated_commit_free(annotated);
            git_repository_free(repo);
            git_libgit2_shutdown();
            return get_git_error(error);
        }

        git_commit *head_commit = nullptr;
        git_commit *their_commit = nullptr;
        int parent_count = 0;
        const git_commit *parents[2] = {nullptr, nullptr};

        git_oid head_oid;
        error = git_reference_name_to_id(&head_oid, repo, "HEAD");
        if (error == 0) {
            error = git_commit_lookup(&head_commit, repo, &head_oid);
            if (error == 0) {
                parents[0] = head_commit;
                parent_count++;
            }
        }

        const git_oid *their_oid = git_annotated_commit_id(annotated);
        error = git_commit_lookup(&their_commit, repo, their_oid);
        if (error == 0) {
            parents[1] = their_commit;
            parent_count++;
        }

        git_signature *sig = nullptr;
        error = git_signature_default(&sig, repo);
        if (error < 0) {
            if (their_commit != nullptr) git_commit_free(their_commit);
            if (head_commit != nullptr) git_commit_free(head_commit);
            git_tree_free(tree);
            git_index_free(index);
            git_annotated_commit_free(annotated);
            git_repository_free(repo);
            git_libgit2_shutdown();
            return get_git_error(error);
        }

        git_oid commit_id;
        std::string merge_msg = "Merge branch '" + branch_name + "'";
        error = git_commit_create(
            &commit_id,
            repo,
            "HEAD",
            sig,
            sig,
            nullptr,
            merge_msg.c_str(),
            tree,
            parent_count,
            parents
        );

        if (error == 0) {
            git_repository_state_cleanup(repo);
        }

        if (their_commit != nullptr) git_commit_free(their_commit);
        if (head_commit != nullptr) git_commit_free(head_commit);
        git_signature_free(sig);
        git_tree_free(tree);
        git_index_free(index);
        git_annotated_commit_free(annotated);
        git_repository_free(repo);
        git_libgit2_shutdown();

        return get_git_error(error);
    }

    git_annotated_commit_free(annotated);
    git_repository_free(repo);
    git_libgit2_shutdown();
    return "error: cannot merge";
}

/**
 * @brief 現在の全ローカルブランチを取得します。
 * @param p_repo_path リポジトリのパス
 * @return Dictionary。キーはブランチ名、値は [hash: String, is_head: bool] の Array。失敗時は空の Dictionary。
 */
Dictionary MyGitClass::get_local_branches(const String &p_repo_path) {
    git_libgit2_init();
    git_repository *repo = nullptr;
    std::string repo_path = p_repo_path.utf8().get_data();
    int error = git_repository_open(&repo, repo_path.c_str());
    if (error < 0) {
        git_libgit2_shutdown();
        return Dictionary();
    }

    git_branch_iterator *iter = nullptr;
    error = git_branch_iterator_new(&iter, repo, GIT_BRANCH_LOCAL);
    if (error < 0) {
        git_repository_free(repo);
        git_libgit2_shutdown();
        return Dictionary();
    }

    Dictionary result;
    git_reference *ref = nullptr;
    git_branch_t branch_type;

    while (git_branch_next(&ref, &branch_type, iter) == 0) {
        const char *branch_name = git_reference_shorthand(ref);
        const git_oid *oid = git_reference_target(ref);
        bool is_head = git_branch_is_head(ref) == 1;

        char hash_str[GIT_OID_SHA1_HEXSIZE + 1];
        git_oid_tostr(hash_str, sizeof(hash_str), oid);

        Array info;
        info.append(String::utf8(hash_str));
        info.append(is_head);
        result[String::utf8(branch_name)] = info;

        git_reference_free(ref);
    }

    git_branch_iterator_free(iter);
    git_repository_free(repo);
    git_libgit2_shutdown();

    return result;
}
