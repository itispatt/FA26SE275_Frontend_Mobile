import '../models/comment.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/recipe.dart';
import '../models/user.dart';

/// Static demo data standing in for a real catalog API. Bookmarks are tracked
/// in [mockBookmarkedRecipeIds] (mutated in place) since there is no backend yet.
final Set<String> mockBookmarkedRecipeIds = {};

const mockBakerStaff = <BakerStaffProfile>[
  BakerStaffProfile(id: 'bs1', name: 'Baker Bao', bio: 'Sourdough and viennoiserie specialist.', recipeIds: ['r1', 'r3']),
  BakerStaffProfile(id: 'bs2', name: 'Chef Lan', bio: 'Cakes and decorating.', recipeIds: ['r2']),
];

const mockRecipes = <Recipe>[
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
  Product(id: 'p1', name: 'Bread Flour 1kg', price: 45000, stock: 120, category: ProductCategory.flour),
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
    items: [
      OrderItem(product: mockProducts[3], quantity: 1, unitPrice: mockProducts[3].price),
    ],
  ),
];
