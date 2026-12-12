import { queryOptions } from "@tanstack/react-query"
import {
  findCustomer,
  getCustomerActivity,
  getCustomerProfile,
  getCustomers,
  getEntry,
  getLedger,
  getOverview,
  getSession,
} from "./api"

export const sessionQuery = queryOptions({
  queryKey: ["session"],
  queryFn: () => getSession(),
  staleTime: 60_000,
})

export const overviewQuery = queryOptions({
  queryKey: ["overview"],
  queryFn: () => getOverview(),
  refetchInterval: 20_000,
})

export const customersQuery = queryOptions({
  queryKey: ["customers"],
  queryFn: () => getCustomers(),
  staleTime: 5 * 60_000,
})

export const ledgerQuery = queryOptions({
  queryKey: ["ledger"],
  queryFn: () => getLedger(),
  refetchInterval: 20_000,
})

export const lookupQuery = (address: string) =>
  queryOptions({
    queryKey: ["lookup", address],
    queryFn: () => findCustomer({ data: address }),
    enabled: address.trim().length > 0,
    staleTime: 30_000,
    retry: false,
  })

export const profileQuery = (id: string) =>
  queryOptions({
    queryKey: ["profile", id],
    queryFn: () => getCustomerProfile({ data: id }),
    staleTime: 60_000,
    retry: false,
  })

export const activityQuery = (username: string) =>
  queryOptions({
    queryKey: ["activity", username],
    queryFn: () => getCustomerActivity({ data: username }),
    enabled: username.length > 0,
    staleTime: 30_000,
    retry: false,
  })

export const entryQuery = (id: string) =>
  queryOptions({
    queryKey: ["entry", id],
    queryFn: () => getEntry({ data: id }),
    staleTime: 10_000,
    retry: false,
  })
