export type Society = {
  id: string;
  name: string;
  sort_order?: number;
};

export type Customer = {
  id: string;
  name: string;
  flat_number: string;
  society_id: string;
  phone: string | null;
  email: string | null;
  is_active: boolean;
  created_at: string;
  societies?: Society | null;
};

export type Entry = {
  id: string;
  customer_id: string;
  total_amount: number;
  description: string | null;
  entry_date: string;
  created_at: string;
};

export type Payment = {
  id: string;
  customer_id: string;
  amount: number;
  mode: "cash" | "online";
  notes: string | null;
  payment_date: string;
  created_at: string;
};

export type CustomerBalance = Customer & {
  totalGiven: number;
  totalPaid: number;
  balance: number;
};

export type AppConfig = {
  id: number;
  owner_email: string;
  owner_name: string;
  business_name: string;
  upi_id: string | null;
  phone: string | null;
  threshold_amount: number;
  language: string;
};

export type TransactionRow =
  | {
      id: string;
      type: "entry";
      date: string;
      amount: number;
      description: string | null;
      created_at: string;
    }
  | {
      id: string;
      type: "payment";
      date: string;
      amount: number;
      mode: "cash" | "online";
      notes: string | null;
      created_at: string;
    };
