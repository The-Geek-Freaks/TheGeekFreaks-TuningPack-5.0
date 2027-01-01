// An ephemeral, local-only WebKitGTK view. The Go process supplies one session via stdin.
#include <gtk/gtk.h>
#include <webkit2/webkit2.h>
#include <stdio.h>
#include <string.h>

static GtkWidget *window;
static WebKitWebView *view;
static gchar *base;
static gboolean checking, ready;
static int result = 1;

static gboolean local(const char *address) {
    if (!address || !g_str_has_prefix(address, base)) return FALSE;
    char next = address[strlen(base)];
    return next == '\0' || next == '#';
}

static gboolean policy(WebKitWebView *web, WebKitPolicyDecision *decision, WebKitPolicyDecisionType kind, gpointer unused) {
    if (kind == WEBKIT_POLICY_DECISION_TYPE_RESPONSE) return FALSE;
    if (kind == WEBKIT_POLICY_DECISION_TYPE_NAVIGATION_ACTION) {
        WebKitNavigationAction *action = webkit_navigation_policy_decision_get_navigation_action(WEBKIT_NAVIGATION_POLICY_DECISION(decision));
        if (local(webkit_uri_request_get_uri(webkit_navigation_action_get_request(action)))) return FALSE;
    }
    webkit_policy_decision_ignore(decision);
    return TRUE;
}

static void failure(WebKitWebView *web, WebKitWebProcessTerminationReason reason, gpointer unused) {
    fputs("TGF: the native web view closed unexpectedly.\n", stderr);
    result = 2;
    gtk_main_quit();
}

static gboolean timeout(gpointer unused) {
    if (!ready) {
        fputs("TGF: the local view did not initialize.\n", stderr);
        gtk_main_quit();
    }
    return G_SOURCE_REMOVE;
}

static void loaded(WebKitUserContentManager *manager, WebKitJavascriptResult *message, gpointer unused) {
    if (ready || !local(webkit_web_view_get_uri(view))) return;
    JSCValue *value = webkit_javascript_result_get_js_value(message);
    if (!jsc_value_is_string(value)) return;
    gchar *text = jsc_value_to_string(value);
    ready = g_strcmp0(text, "ready") == 0;
    g_free(text);
    if (!ready) return;
    result = 0;
    if (checking) {
        puts("TGF_WINDOW_OK WebKitGTK");
        gtk_main_quit();
    } else {
        puts("TGF_WINDOW_READY");
        fflush(stdout);
    }
}

static void save(WebKitUserContentManager *manager, WebKitJavascriptResult *message, gpointer unused) {
    if (!ready || checking || !local(webkit_web_view_get_uri(view))) return;
    JSCValue *value = webkit_javascript_result_get_js_value(message);
    if (!jsc_value_is_string(value)) return;
    gchar *text = jsc_value_to_string(value);
    gchar *data = strchr(text, '\n');
    if (!data || strlen(text) > 16 * 1024 * 1024) { g_free(text); return; }
    *data++ = '\0';
    if (!g_regex_match_simple("\\A[A-Za-z0-9_-]{1,48}\\z", text, 0, 0) || (*data != '{' && *data != '[')) {
        g_free(text);
        return;
    }
    GtkWidget *dialog = gtk_file_chooser_dialog_new("TGF · JSON", GTK_WINDOW(window),
        GTK_FILE_CHOOSER_ACTION_SAVE, "_Cancel", GTK_RESPONSE_CANCEL, "_Save", GTK_RESPONSE_ACCEPT, NULL);
    GtkFileChooser *picker = GTK_FILE_CHOOSER(dialog);
    gtk_file_chooser_set_do_overwrite_confirmation(picker, TRUE);
    gchar *name = g_strdup_printf("TGF5-%s.json", text);
    gtk_file_chooser_set_current_name(picker, name);
    g_free(name);
    if (gtk_dialog_run(GTK_DIALOG(dialog)) == GTK_RESPONSE_ACCEPT) {
        gchar *path = gtk_file_chooser_get_filename(picker);
        gboolean ok = path && g_str_has_suffix(path, ".json") && g_file_set_contents(path, data, -1, NULL);
        webkit_web_view_evaluate_javascript(view, ok ? "window.tgfSaved(true)" : "window.tgfSaved(false)",
                                            -1, NULL, NULL, NULL, NULL, NULL);
        g_free(path);
    }
    gtk_widget_destroy(dialog);
    g_free(text);
}

int main(int argc, char **argv) {
    checking = argc == 2 && !strcmp(argv[1], "--check");
    char address[144];
    if (!fgets(address, sizeof(address), stdin)) return 3;
    g_strchomp(address);
    if (!g_regex_match_simple("\\Ahttp://127\\.0\\.0\\.1:[0-9]{1,5}/#[0-9a-f]{64}\\z", address, 0, 0)) return 3;
    base = g_strndup(address, strchr(address, '#') - address);
    if (!gtk_init_check(NULL, NULL)) { g_free(base); return 4; }
    g_set_application_name("TGF Tuning Pack 5.0.2");
    window = gtk_window_new(GTK_WINDOW_TOPLEVEL);
    gtk_window_set_title(GTK_WINDOW(window), "TGF Tuning Pack 5.0.2");
    gtk_window_set_default_size(GTK_WINDOW(window), 1140, 780);
    WebKitWebContext *context = webkit_web_context_new_ephemeral();
    view = WEBKIT_WEB_VIEW(webkit_web_view_new_with_context(context));
    g_object_unref(context);
    WebKitUserContentManager *manager = webkit_web_view_get_user_content_manager(view);
    g_signal_connect(manager, "script-message-received::tgfReady", G_CALLBACK(loaded), NULL);
    g_signal_connect(manager, "script-message-received::tgfSave", G_CALLBACK(save), NULL);
    if (!webkit_user_content_manager_register_script_message_handler(manager, "tgfReady") ||
        !webkit_user_content_manager_register_script_message_handler(manager, "tgfSave")) return 5;
    g_signal_connect(view, "decide-policy", G_CALLBACK(policy), NULL);
    g_signal_connect(view, "web-process-terminated", G_CALLBACK(failure), NULL);
    g_signal_connect(window, "destroy", G_CALLBACK(gtk_main_quit), NULL);
    gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));
    gtk_widget_show_all(window);
    webkit_web_view_load_uri(view, address);
    if (checking) g_timeout_add_seconds(80, timeout, NULL);
    gtk_main();
    g_free(base);
    return result;
}
