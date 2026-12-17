export type Category = { id: string; name: string; sort_order: number };
export type Product = { id: string; category_id: string | null; name: string; description: string | null; price: number; image_url: string | null; is_available: boolean };
export type Offer = { id: string; title: string; description: string | null; expires_at: string; is_active: boolean };
export type Order = { id: string; order_no: number; order_type: "dine_in" | "pickup"; table_number: number | null; customer_name: string | null; customer_phone: string | null; notes: string | null; status: "new" | "preparing" | "ready" | "completed" | "cancelled"; payment_status: "unpaid" | "paid"; total: number; created_at: string; order_items?: { id: string; product_name: string; quantity: number; unit_price: number }[] };
