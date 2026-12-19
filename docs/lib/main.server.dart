/// The entrypoint for the **server** environment.
///
/// The [main] method will only be executed on the server during pre-rendering.
/// To run code on the client, check the `main.client.dart` file.
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/server.dart';
import 'package:jaspr_content/components/callout.dart';
import 'package:jaspr_content/components/code_block.dart';
import 'package:jaspr_content/components/github_button.dart';
import 'package:jaspr_content/components/header.dart';
import 'package:jaspr_content/components/image.dart';
import 'package:jaspr_content/components/sidebar.dart';
import 'package:jaspr_content/components/theme_toggle.dart';
import 'package:jaspr_content/jaspr_content.dart';
import 'package:jaspr_content/theme.dart';

import 'components/snippet.dart';
import 'main.server.options.dart';

void main() {
  Jaspr.initializeApp(
    options: defaultServerOptions,
  );

  runApp(
    ContentApp(
      templateEngine: MustacheTemplateEngine(),
      parsers: [
        MarkdownParser(),
      ],
      extensions: [
        HeadingAnchorsExtension(),
        TableOfContentsExtension(),
      ],
      components: [
        Callout(),
        CodeBlock(
          grammars: const {
            'yaml': _yamlGrammar,
          },
        ),
        Snippet(),
        Image(zoom: true),
      ],
      layouts: [
        DocsLayout(
          header: Header(
            title: 'data_layer',
            logo: '/images/icon.png',
            items: [
              a(
                href: '/demo/',
                styles: Styles(
                  display: Display.inlineFlex,
                  alignItems: AlignItems.center,
                  justifyContent: JustifyContent.center,
                  padding: Padding.symmetric(horizontal: 12.px, vertical: 7.px),
                  radius: BorderRadius.circular(6.px),
                  backgroundColor: ThemeColors.blue.$500,
                  color: Colors.white,
                  fontSize: 0.875.rem,
                  fontWeight: FontWeight.w600,
                  lineHeight: 1.em,
                  textDecoration: TextDecoration.none,
                ),
                [Component.text('Live Demo')],
              ),
              ThemeToggle(),
              GitHubButton(repo: 'craiglabenz/dash_data_layer'),
            ],
          ),
          sidebar: Sidebar(
            groups: [
              SidebarGroup(
                links: [
                  SidebarLink(text: 'Overview', href: '/'),
                  SidebarLink(text: 'Getting Started', href: '/getting-started'),
                  SidebarLink(text: 'Architecture', href: '/architecture'),
                  SidebarLink(text: 'Live Explorer Demo', href: '/demo/'),
                ],
              ),
              SidebarGroup(
                title: 'Core Guides',
                links: [
                  SidebarLink(
                    text: 'Loading & Writing Data',
                    href: '/guides/loading-and-writing',
                  ),
                  SidebarLink(
                    text: 'Caching, TTL & Stale Data',
                    href: '/guides/caching-and-ttl',
                  ),
                  SidebarLink(
                    text: 'Filtering & Pagination',
                    href: '/guides/filtering-and-pagination',
                  ),
                  SidebarLink(
                    text: 'Offline & Retries',
                    href: '/guides/retries-and-offline',
                  ),
                  SidebarLink(
                    text: 'Streaming & DTOs',
                    href: '/guides/streaming-and-dtos',
                  ),
                ],
              ),
              SidebarGroup(
                title: 'Sources',
                links: [
                  SidebarLink(
                    text: 'Local Sources',
                    href: '/sources/local-sources',
                  ),
                  SidebarLink(
                    text: 'Remote & Proxy Sources',
                    href: '/sources/remote-and-proxy-sources',
                  ),
                ],
              ),
              SidebarGroup(
                title: 'Add-on Packages',
                links: [
                  SidebarLink(text: 'data_layer_hive', href: '/packages/hive'),
                  SidebarLink(
                    text: 'data_layer_flutter',
                    href: '/packages/flutter',
                  ),
                  SidebarLink(
                    text: 'Firestore & Admin',
                    href: '/packages/firestore',
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
      theme: ContentTheme(
        primary: ThemeColor(ThemeColors.blue.$600, dark: ThemeColors.sky.$400),
        background: ThemeColor(
          ThemeColors.slate.$50,
          dark: ThemeColors.zinc.$950,
        ),
        colors: [
          ContentColors.quoteBorders.apply(ThemeColors.blue.$500),
        ],
      ),
    ),
  );
}

const _yamlGrammar = r'''
{
  "name": "YAML",
  "scopeName": "source.yaml",
  "patterns": [
    {
      "name": "comment.line.number-sign.yaml",
      "match": "#.*$"
    },
    {
      "name": "entity.name.tag.yaml",
      "match": "^\\s*[a-zA-Z0-9_.-]+(?=\\s*:)"
    },
    {
      "name": "string.quoted.single.yaml",
      "match": "'[^']*'"
    },
    {
      "name": "string.quoted.double.yaml",
      "match": "\"[^\"]*\""
    },
    {
      "name": "constant.numeric.yaml",
      "match": "(?<=:\\s)\\^?[0-9][0-9.+a-zA-Z-]*"
    }
  ]
}
''';
