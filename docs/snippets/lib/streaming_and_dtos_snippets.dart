import 'package:data_layer/data_layer.dart';

// #docregion dto_sealed_union
class BlogPost {
  const BlogPost({
    required this.id,
    required this.title,
    required this.body,
    required this.authorId,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final String authorId;
  final DateTime createdAt;

  Json toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'authorId': authorId,
    'createdAt': createdAt.toIso8601String(),
  };

  factory BlogPost.fromJson(Json json) => BlogPost(
    id: json['id'] as String,
    title: json['title'] as String,
    body: json['body'] as String,
    authorId: json['authorId'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
  );
}

sealed class BlogPostDTO {
  const BlogPostDTO();

  Json toJson();

  static BlogPostDTO fromJson(Json json) => json.containsKey('authorId')
      ? CreateBlogPost(
          title: json['title'] as String,
          body: json['body'] as String,
          authorId: json['authorId'] as String,
        )
      : UpdateBlogPost(
          title: json['title'] as String?,
          body: json['body'] as String?,
        );
}

final class CreateBlogPost extends BlogPostDTO {
  const CreateBlogPost({
    required this.title,
    required this.body,
    required this.authorId,
  });

  final String title;
  final String body;
  final String authorId;

  @override
  Json toJson() => {'title': title, 'body': body, 'authorId': authorId};
}

final class UpdateBlogPost extends BlogPostDTO {
  const UpdateBlogPost({this.title, this.body});

  final String? title;
  final String? body;

  @override
  Json toJson() => {
    if (title != null) 'title': title,
    if (body != null) 'body': body,
  };
}
// #enddocregion dto_sealed_union

Future<void> messageRepositoryExamples(RestApi restClient) async {
  final blogPostBindings = Bindings<BlogPost>(
    fromJson: BlogPost.fromJson,
    toJson: (post) => post.toJson(),
    getId: (post) => post.id,
  );

  // #docregion message_repository_usage
  final dtoBindings = Bindings<BlogPostDTO>(
    fromJson: BlogPostDTO.fromJson,
    toJson: (dto) => dto.toJson(),
    getId: (_) => null,
  );

  final messageRepository = MessageRepository<BlogPost, BlogPostDTO>(
    SourceList<BlogPost>(
      bindings: blogPostBindings,
      sources: [
        LocalMemorySource<BlogPost>(bindings: blogPostBindings),
        RestSource<BlogPost>(
          bindings: blogPostBindings,
          getListUrl: () => ApiUrl(path: '/blog_posts'),
          getDetailUrl: (id) => ApiUrl(path: '/blog_posts/$id'),
          restApi: restClient,
        ),
      ],
    ),
    messageBindings: dtoBindings,
  );

  final savedPost = await messageRepository.sendMessage(
    const CreateBlogPost(
      title: 'Using data_layer',
      body: 'Declarative caching for Dart & Flutter.',
      authorId: 'author-1',
    ),
  );

  final updatedPost = await messageRepository.sendMessage(
    const UpdateBlogPost(body: 'Updated body content!'),
    targetId: savedPost?.id,
  );
  // #enddocregion message_repository_usage
}
