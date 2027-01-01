insert into public.coin_packages
  (package_key, coin_amount, price_irr, currency_code, is_active, metadata)
values
  ('coins_100',100,100000,'IRR',true,
   '{"title":"بسته شروع","discount_percent":0,"sort_order":1,"badge":"شروع","marketing_text":"برای تجربه اولیه گپینو","base_price_irr":100000,"savings_irr":0}'::jsonb),
  ('coins_500',500,475000,'IRR',true,
   '{"title":"بسته اقتصادی","discount_percent":5,"sort_order":2,"badge":"اقتصادی","marketing_text":"خرید بیشتر، پرداخت کمتر","base_price_irr":500000,"savings_irr":25000}'::jsonb),
  ('coins_1000',1000,900000,'IRR',true,
   '{"title":"بسته محبوب","discount_percent":10,"sort_order":3,"badge":"محبوب‌ترین","marketing_text":"انتخاب متعادل و به‌صرفه","base_price_irr":1000000,"savings_irr":100000}'::jsonb),
  ('coins_2500',2500,2125000,'IRR',true,
   '{"title":"بسته ویژه","discount_percent":15,"sort_order":4,"badge":"ویژه","marketing_text":"ارزش خرید بالاتر","base_price_irr":2500000,"savings_irr":375000}'::jsonb),
  ('coins_5000',5000,4000000,'IRR',true,
   '{"title":"بسته حرفه‌ای","discount_percent":20,"sort_order":5,"badge":"حرفه‌ای","marketing_text":"مناسب کاربران فعال","base_price_irr":5000000,"savings_irr":1000000}'::jsonb),
  ('coins_10000',10000,7500000,'IRR',true,
   '{"title":"بسته طلایی","discount_percent":25,"sort_order":6,"badge":"طلایی","marketing_text":"صرفه‌جویی بیشتر در خرید عمده","base_price_irr":10000000,"savings_irr":2500000}'::jsonb),
  ('coins_15000',15000,10500000,'IRR',true,
   '{"title":"بسته الماسی","discount_percent":30,"sort_order":7,"badge":"الماسی","marketing_text":"ارزش ویژه برای خریداران بزرگ","base_price_irr":15000000,"savings_irr":4500000}'::jsonb),
  ('coins_20000',20000,13000000,'IRR',true,
   '{"title":"بسته پلاتینیوم","discount_percent":35,"sort_order":8,"badge":"بیشترین صرفه","marketing_text":"بالاترین تخفیف حجمی","base_price_irr":20000000,"savings_irr":7000000}'::jsonb)
on conflict (package_key) do update set
  coin_amount=excluded.coin_amount,
  price_irr=excluded.price_irr,
  currency_code=excluded.currency_code,
  is_active=true,
  metadata=excluded.metadata,
  updated_at=now();