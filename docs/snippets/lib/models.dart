import 'package:data_layer/data_layer.dart';

class User {
  const User({
    this.id,
    required this.name,
    this.isActive = true,
  });

  final String? id;
  final String name;
  final bool isActive;

  User copyWith({String? id, String? name, bool? isActive}) => User(
    id: id ?? this.id,
    name: name ?? this.name,
    isActive: isActive ?? this.isActive,
  );

  Json toJson() => {'id': id, 'name': name, 'isActive': isActive};

  factory User.fromJson(Json json) => User(
    id: json['id'] as String?,
    name: json['name'] as String,
    isActive: json['isActive'] as bool? ?? true,
  );
}

final sharedUserBindings = Bindings<User>(
  fromJson: User.fromJson,
  toJson: (user) => user.toJson(),
  getId: (user) => user.id,
);

class Post {
  const Post({this.id, required this.title});

  final String? id;
  final String title;

  Json toJson() => {'id': id, 'title': title};

  factory Post.fromJson(Json json) =>
      Post(id: json['id'] as String?, title: json['title'] as String);
}

final sharedPostBindings = Bindings<Post>(
  fromJson: Post.fromJson,
  toJson: (post) => post.toJson(),
  getId: (post) => post.id,
);

class ActiveUsersFilter extends Filter implements LocalFilter<User> {
  const ActiveUsersFilter();

  @override
  bool matches(User item) => item.isActive;

  @override
  CacheKey get cacheKey => 'active-users';

  @override
  Json toJson() => {'isActive': true};

  @override
  Params toParams() => {'isActive': 'true'};
}

class InactiveUsersFilter extends Filter {
  const InactiveUsersFilter();

  @override
  CacheKey get cacheKey => 'inactive-users';

  @override
  Json toJson() => {'isActive': false};

  @override
  Params toParams() => {'isActive': 'false'};
}

class CreatedWithin extends Filter {
  const CreatedWithin(this.window);

  final Duration window;

  @override
  CacheKey get cacheKey => 'created-within-${window.inSeconds}';

  @override
  Json toJson() => {'createdWithinSeconds': window.inSeconds};

  @override
  Params toParams() => {'createdWithinSeconds': '${window.inSeconds}'};
}

class MyModel {
  const MyModel({this.id, required this.name});

  final String? id;
  final String name;

  Json toJson() => {'id': id, 'name': name};

  factory MyModel.fromJson(Json json) =>
      MyModel(id: json['id'] as String?, name: json['name'] as String);

  static final bindings = Bindings<MyModel>(
    fromJson: MyModel.fromJson,
    toJson: (m) => m.toJson(),
    getId: (m) => m.id,
  );
}
