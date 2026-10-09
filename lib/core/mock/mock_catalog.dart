import '../models/comment.dart';
import '../models/notification.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/profile_details.dart';
import '../models/quote.dart';
import '../models/recipe.dart';
import '../models/user.dart';

/// Static demo data standing in for a real catalog API. Bookmarks are tracked
/// in [mockBookmarkedRecipeIds] (mutated in place) since there is no backend yet.
final Set<String> mockBookmarkedRecipeIds = {};

const mockBakerStaff = <BakerStaffProfile>[
  BakerStaffProfile(id: 'bs1', name: 'Baker Bao', bio: 'Sourdough and viennoiserie specialist.', recipeIds: ['r1', 'r3']),
  BakerStaffProfile(id: 'bs2', name: 'Chef Lan', bio: 'Cakes and decorating.', recipeIds: ['r2']),
];

final mockRecipes = <Recipe>[
  Recipe(
    id: 'r1',
    title: 'Classic Sourdough Loaf',
    description: 'A naturally leavened loaf with a crisp crust and open crumb.',
    difficulty: RecipeDifficulty.medium,
    prepTimeMinutes: 40,
    bakeTimeMinutes: 45,
    category: 'Bread',
    bakerStaffId: 'bs1',
    bakerStaffName: 'Baker Bao',
    rating: Rating(average: 4.6, count: 128),
    servings: 2,
    tools: ['Dutch oven', 'Bench scraper', 'Proofing basket'],
    ingredients: [
      RecipeIngredient(id: 'i1', name: 'Bread flour', quantity: '500g', productId: 'p1'),
      RecipeIngredient(id: 'i2', name: 'Water', quantity: '350ml'),
      RecipeIngredient(id: 'i3', name: 'Sourdough starter', quantity: '100g'),
      RecipeIngredient(id: 'i4', name: 'Salt', quantity: '10g'),
    ],
    steps: [
      RecipeStep(stepNumber: 1, instruction: 'Mix flour and water, rest 30 minutes (autolyse).'),
      RecipeStep(stepNumber: 2, instruction: 'Add starter and salt, mix until combined.'),
      RecipeStep(stepNumber: 3, instruction: 'Bulk ferment 4-5 hours with folds every 30 minutes.'),
      RecipeStep(stepNumber: 4, instruction: 'Shape, proof overnight in the fridge.'),
      RecipeStep(stepNumber: 5, instruction: 'Bake at 230°C in a covered pot for 45 minutes.'),
    ],
    comments: [
      Comment(
        id: 'c1',
        authorName: 'Minh Anh',
        content: 'Great recipe! The crust came out perfectly crisp.',
        stars: 5,
        createdAt: DateTime(2026, 9, 2),
        replies: [
          Comment(id: 'c1r1', authorName: 'Baker Bao', content: 'Thank you! Glad it worked out.', stars: 0, createdAt: DateTime(2026, 9, 2, 10)),
        ],
      ),
      Comment(id: 'c2', authorName: 'Thu Hang', content: 'Mine did not rise as much, any tips?', stars: 3, createdAt: DateTime(2026, 9, 4)),
      Comment(id: 'c3', authorName: 'Ngoc Lan', content: 'Solid everyday loaf recipe.', stars: 4, createdAt: DateTime(2026, 9, 6)),
    ],
  ),
  Recipe(
    id: 'r2',
    title: 'Vanilla Birthday Cake',
    description: 'A soft vanilla sponge with buttercream frosting.',
    difficulty: RecipeDifficulty.easy,
    prepTimeMinutes: 25,
    bakeTimeMinutes: 30,
    category: 'Cake',
    bakerStaffId: 'bs2',
    bakerStaffName: 'Chef Lan',
    rating: Rating(average: 4.8, count: 94),
    servings: 8,
    tools: ['Stand mixer', '8-inch cake pan', 'Offset spatula'],
    ingredients: [
      RecipeIngredient(id: 'i5', name: 'Cake flour', quantity: '300g', productId: 'p2'),
      RecipeIngredient(id: 'i6', name: 'Sugar', quantity: '250g', productId: 'p3'),
      RecipeIngredient(id: 'i7', name: 'Butter', quantity: '200g', productId: 'p4'),
      RecipeIngredient(id: 'i8', name: 'Eggs', quantity: '4'),
    ],
    steps: [
      RecipeStep(stepNumber: 1, instruction: 'Cream butter and sugar until pale and fluffy.'),
      RecipeStep(stepNumber: 2, instruction: 'Add eggs one at a time, then sifted flour.'),
      RecipeStep(stepNumber: 3, instruction: 'Bake at 175°C for 30 minutes.'),
      RecipeStep(stepNumber: 4, instruction: 'Cool fully, then frost with buttercream.'),
    ],
  ),
  Recipe(
    id: 'r3',
    title: 'Butter Croissants',
    description: 'Flaky, laminated pastry with a buttery crumb.',
    difficulty: RecipeDifficulty.hard,
    prepTimeMinutes: 90,
    bakeTimeMinutes: 20,
    category: 'Pastry',
    bakerStaffId: 'bs1',
    bakerStaffName: 'Baker Bao',
    rating: Rating(average: 4.4, count: 61),
    servings: 8,
    tools: ['Rolling pin', 'Dough sheeter', 'Pastry brush'],
    ingredients: [
      RecipeIngredient(id: 'i9', name: 'Flour', quantity: '500g', productId: 'p1'),
      RecipeIngredient(id: 'i10', name: 'Butter block', quantity: '250g', productId: 'p4'),
      RecipeIngredient(id: 'i11', name: 'Milk', quantity: '150ml'),
      RecipeIngredient(id: 'i12', name: 'Yeast', quantity: '7g'),
    ],
    steps: [
      RecipeStep(stepNumber: 1, instruction: 'Make the dough and chill overnight.'),
      RecipeStep(stepNumber: 2, instruction: 'Laminate with butter block, three folds.'),
      RecipeStep(stepNumber: 3, instruction: 'Shape into croissants, proof 2 hours.'),
      RecipeStep(stepNumber: 4, instruction: 'Bake at 200°C for 18-20 minutes.'),
    ],
  ),
];

const mockProducts = <Product>[
  Product(
    id: 'p1',
    name: 'Bread Flour 1kg',
    price: 45000,
    stock: 120,
    category: ProductCategory.flour,
    description: 'High-protein (13%) flour for chewy, open-crumb loaves with a crisp crust.',
    brand: 'Vinh Phat',
    storageGuide: 'Store in a cool, dry place away from moisture. Best used within 12 months.',
    units: [
      ProductUnit(id: 'u1', name: '1kg bag', price: 45000, isDefault: true),
      ProductUnit(id: 'u2', name: '25kg sack', price: 1050000),
    ],
  ),
  Product(id: 'p2', name: 'Cake Flour 1kg', price: 48000, stock: 80, category: ProductCategory.flour),
  Product(id: 'p3', name: 'Caster Sugar 1kg', price: 32000, stock: 150, category: ProductCategory.sugar),
  Product(id: 'p4', name: 'Unsalted Butter 500g', price: 95000, stock: 60, category: ProductCategory.dairy),
  Product(id: 'p5', name: 'Stand Mixer', price: 3200000, stock: 5, category: ProductCategory.equipment),
  Product(id: 'p6', name: 'Piping Tip Set', price: 120000, stock: 0, category: ProductCategory.decoration),
];

final mockOrders = <Order>[
  Order(
    id: 'ORD-1001',
    createdAt: DateTime.now().subtract(const Duration(days: 1)),
    status: OrderStatus.shipping,
    total: 185000,
    shippingAddress: '123 Nguyen Trai, Hanoi',
    note: 'Please deliver during office hours.',
    shipment: const ShipmentInfo(provider: 'GoShip', trackingCode: 'GOSHIP2026100512345'),
    payment: const PaymentInfo(method: 'Cash on delivery', status: 'Pending'),
    items: [
      OrderItem(product: mockProducts[0], quantity: 2, unitPrice: mockProducts[0].price),
      OrderItem(product: mockProducts[2], quantity: 1, unitPrice: mockProducts[2].price),
    ],
  ),
  Order(
    id: 'ORD-1000',
    createdAt: DateTime.now().subtract(const Duration(days: 6)),
    status: OrderStatus.completed,
    total: 95000,
    shippingAddress: '123 Nguyen Trai, Hanoi',
    shipment: const ShipmentInfo(provider: 'GoShip', trackingCode: 'GOSHIP2026092012001'),
    payment: const PaymentInfo(method: 'Bank transfer', status: 'Paid'),
    items: [
      OrderItem(product: mockProducts[3], quantity: 1, unitPrice: mockProducts[3].price),
    ],
  ),
];

final mockNotifications = <AppNotification>[
  AppNotification(
    id: 'n1',
    content: 'Order ORD-1001 is on its way!',
    createdAt: DateTime.now().subtract(const Duration(hours: 2)),
    refType: NotificationRefType.order,
    refId: 'ORD-1001',
  ),
  AppNotification(
    id: 'n2',
    content: 'Recipe "Classic Sourdough Loaf" was just updated.',
    createdAt: DateTime.now().subtract(const Duration(hours: 5)),
    refType: NotificationRefType.recipe,
    refId: 'r1',
  ),
  AppNotification(
    id: 'n3',
    content: 'Your quote request has been responded to.',
    createdAt: DateTime.now().subtract(const Duration(days: 1)),
    refType: NotificationRefType.system,
    isRead: true,
  ),
  AppNotification(
    id: 'n4',
    content: 'Shipment GOSHIP2026092012001 was delivered.',
    createdAt: DateTime.now().subtract(const Duration(days: 6)),
    refType: NotificationRefType.shipment,
    refId: 'ORD-1000',
    isRead: true,
  ),
];

final mockQuotes = <QuoteRequest>[
  QuoteRequest(
    id: 'q1',
    content: 'I need a bulk quote for a wedding event with 200 guests.',
    status: QuoteStatus.responded,
    createdAt: DateTime.now().subtract(const Duration(days: 14)),
    details: [const QuoteDetail(productId: 'p1', productName: 'Bread Flour 1kg', quantity: 50)],
  ),
  QuoteRequest(
    id: 'q2',
    content: 'Need a monthly supply quote for a small bakery.',
    status: QuoteStatus.pending,
    createdAt: DateTime.now().subtract(const Duration(days: 2)),
    details: [
      const QuoteDetail(productId: 'p3', productName: 'Caster Sugar 1kg', quantity: 20),
      const QuoteDetail(productId: 'p2', productName: 'Cake Flour 1kg', quantity: 30),
    ],
  ),
];

const mockAllHobbies = <Hobby>[
  Hobby(id: 'h1', name: 'Bread'),
  Hobby(id: 'h2', name: 'Cakes'),
  Hobby(id: 'h3', name: 'Cookies'),
  Hobby(id: 'h4', name: 'Pastry'),
  Hobby(id: 'h5', name: 'Croissants'),
  Hobby(id: 'h6', name: 'Decorating'),
];

final mockProfileDetails = CustomerProfileDetails(
  phone: '0901234567',
  address: '123 Nguyen Trai, District 5, Ho Chi Minh City',
  skillLevel: SkillLevel.intermediate,
  hobbies: [mockAllHobbies[0], mockAllHobbies[1]],
);
