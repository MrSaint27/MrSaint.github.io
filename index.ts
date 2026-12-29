// Supabase Edge Function: create-order
// Deploy with: supabase functions deploy create-order
// Required secrets: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY
import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const catalog: Record<string, { name: string; price: number }> = {
  "cv-resume": { name: "Professional CV/Resume Design", price: 350 },
  "social-branding": { name: "Social Media Business Branding", price: 400 },
  "invitations-ads": { name: "Invitations & Advertisements", price: 300 },
  "minimal-video": { name: "Minimal Video Editing", price: 500 },
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed." }, 405);
  try {
    const body = await req.json();
    const name = String(body?.customer?.name ?? "").trim();
    const email = String(body?.customer?.email ?? "").trim().toLowerCase();
    const phone = String(body?.customer?.phone ?? "").trim();
    const notes = String(body?.notes ?? "").trim().slice(0, 1000);
    const items = body?.items;
    if (!name || name.length > 120 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254 || !phone || phone.length > 40) {
      return json({ error: "Please provide a valid name, email address and phone number." }, 400);
    }
    if (!Array.isArray(items) || items.length < 1 || items.length > 20) return json({ error: "Your cart is empty or invalid." }, 400);
    const checkoutToken = crypto.randomUUID();
    const lines = [];
    let total = 0;
    for (const item of items) {
      const product = catalog[String(item?.product_id ?? "")];
      const qty = Number(item?.quantity);
      if (!product || !Number.isInteger(qty) || qty < 1 || qty > 50) return json({ error: "One or more cart items are invalid." }, 400);
      lines.push({ product_id: String(item.product_id), product_name: product.name, unit_price: product.price, quantity: qty });
      total += product.price * qty;
    }
    if (!Number.isFinite(total) || total > 1000000) return json({ error: "Order total is invalid." }, 400);

    const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    const { data: customer, error: customerError } = await supabase.from("customers")
      .upsert({ full_name: name, email, phone, updated_at: new Date().toISOString() }, { onConflict: "email" })
      .select("id").single();
    if (customerError) throw customerError;

    const orderNumber = "MS-" + new Date().toISOString().slice(0,10).replaceAll("-","") + "-" + crypto.randomUUID().slice(0,8).toUpperCase();
    const { data: order, error: orderError } = await supabase.from("orders").insert({
      order_number: orderNumber, customer_id: customer.id, total_amount: total,
      currency: "ZAR", status: "new", payment_status: "not_connected",
      notes, checkout_token: checkoutToken
    }).select("id,order_number").single();
    if (orderError) throw orderError;
    const { error: linesError } = await supabase.from("order_items").insert(lines.map(line => ({ ...line, order_id: order.id })));
    if (linesError) {
      await supabase.from("orders").delete().eq("id", order.id);
      throw linesError;
    }
    return json({ ok: true, order_number: order.order_number, message: "Order submitted. No payment was taken." }, 201);
  } catch (error) {
    console.error("create-order failed", error);
    return json({ error: "We could not save your order. Please try again or contact Mr Saint." }, 500);
  }
});
